// Package admin answers the desktop window and the commands typed on this computer.
// They arrive through the control socket. Phones have no way to reach any of this.
package admin

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"phonedeck/service/internal/activity"
	"phonedeck/service/internal/claude"
	"phonedeck/service/internal/config"
	"phonedeck/service/internal/control"
	"phonedeck/service/internal/identity"
	"phonedeck/service/internal/pairing"
	"phonedeck/service/internal/platform"
	"phonedeck/service/internal/runner"
	"phonedeck/service/internal/server"
	"phonedeck/service/internal/usb"
)

// Admin holds the running service.
type Admin struct {
	Server  *server.Server
	USB     *usb.Watcher
	Version string
	Quit    func()
	Claude  claude.Hooks
}

// State is everything the window shows, apart from the activity list.
type State struct {
	Version string       `json:"version"`
	OS      string       `json:"os"`     // "Windows", to show
	System  string       `json:"system"` // "windows", as in config.json
	Host    string       `json:"host"`   // the name phones see
	Paused  bool         `json:"paused"`
	ADB     bool         `json:"adb"` // the USB tool works
	Phones  []Phone      `json:"phones"`
	Plugged []Plugged    `json:"plugged"`
	Config  *config.Edit `json:"config,omitempty"`
	Shots   string       `json:"shots"`             // the folder for screenshots, also when none was chosen
	Claude  string       `json:"claude,omitempty"`  // on or off. Empty when Claude Code is not on this computer
	Problem string       `json:"problem,omitempty"` // what is wrong with config.json
}

type Phone struct {
	ID        string    `json:"id"`
	Name      string    `json:"name"`
	Paired    time.Time `json:"paired"`
	Connected bool      `json:"connected"`
}

// Plugged is a phone on the cable, paired or not.
type Plugged struct {
	Serial string `json:"serial"`
	Name   string `json:"name"`
	Ready  bool   `json:"ready"` // false until the phone allows this computer
	Paired bool   `json:"paired"`
}

// Outcome is what trying a button gave.
type Outcome struct {
	OK     bool   `json:"ok"`
	Line   string `json:"line"`
	Output string `json:"output"`
}

// Handle answers one request.
func (a *Admin) Handle(ctx context.Context, r control.Request, reply func(control.Reply)) error {
	say := func(s string) { reply(control.Reply{Text: s}) }
	give := func(v any) { reply(control.Reply{Data: v}) }
	s := a.Server
	switch r.Cmd {
	case "state":
		give(a.state())
		return nil
	case "pair":
		return a.pair(ctx, r.Arg, say)
	case "phones", "remove":
		return Manage(s.Phones, s, r, say)
	case "remove-all":
		for _, p := range s.Phones.List() {
			if _, err := s.Phones.Remove(p.ID); err != nil {
				return err
			}
			s.Disconnect(p.ID)
		}
		return nil
	case "save":
		var e config.Edit
		if err := json.Unmarshal(r.Body, &e); err != nil {
			return errors.New("That could not be read")
		}
		return config.Apply(s.Dir, e)
	case "try":
		var act config.Action
		if err := json.Unmarshal(r.Body, &act); err != nil {
			return errors.New("That could not be read")
		}
		if err := act.Check(); err != nil {
			return err
		}
		give(outcome(s.Do(act)))
		return nil
	case "templates":
		engine := (&config.Config{}).Engine()
		if c, err := config.Load(s.Dir); err == nil {
			engine = c.Engine()
		}
		list := []config.Template{}
		for _, name := range config.Templates() {
			t, err := config.GetTemplate(name, engine)
			if err != nil {
				return err
			}
			list = append(list, t)
		}
		give(list)
		return nil
	case "activity":
		list, err := s.Log.Recent(500)
		if list == nil {
			list = []activity.Entry{}
		}
		give(list)
		return err
	case "clear-activity":
		return s.Log.Clear()
	case "pause":
		s.Pause(r.Arg == "on")
		return nil
	case "news":
		var n claude.News
		if err := json.Unmarshal(r.Body, &n); err != nil {
			return errors.New("That could not be read")
		}
		s.Tell(n)
		return nil
	case "claude":
		on := r.Arg == "on"
		if err := a.Claude.Set(on); err != nil {
			return err
		}
		if on {
			s.Tell(claude.News{Kind: "done", Title: "Claude Code is connected", Line: "It will tell you here when it finishes or needs an answer"})
		}
		return nil
	case "quit":
		a.Quit()
		return nil
	}
	return fmt.Errorf("unknown command %q", r.Cmd)
}

func outcome(r runner.Result, err error) Outcome {
	if err != nil {
		return Outcome{Line: err.Error(), Output: r.Output}
	}
	return Outcome{OK: true, Line: r.Line, Output: r.Output}
}

func (a *Admin) state() State {
	s := a.Server
	st := State{
		Version: a.Version, OS: platform.OSName, System: platform.OSKey, Paused: s.Paused(), ADB: a.USB.Works(),
		Phones: []Phone{}, Plugged: []Plugged{},
	}
	if a.Claude.Installed() {
		st.Claude = "off"
		if a.Claude.On() {
			st.Claude = "on"
		}
	}
	on := s.Connected()
	serials := map[string]bool{}
	for _, p := range s.Phones.List() {
		st.Phones = append(st.Phones, Phone{p.ID, p.Name, p.Paired, on[p.ID]})
		serials[p.Device] = true
	}
	for _, d := range a.USB.List() {
		st.Plugged = append(st.Plugged, Plugged{d.Serial, d.Model, d.State == "device", serials[d.Serial]})
	}
	if c, err := config.Load(s.Dir); err != nil {
		st.Problem = err.Error()
	} else {
		st.Host = c.Name
		st.Shots, _ = c.ScreenshotFolder()
	}
	if e, err := config.Current(s.Dir); err == nil {
		st.Config = &e
	}
	return st
}

func (a *Admin) pair(ctx context.Context, serial string, say func(string)) error {
	d, err := a.USB.Pick(serial)
	if err != nil {
		return err
	}
	cfg, err := config.Load(a.Server.Dir)
	if err != nil {
		return err
	}
	name := d.Model
	if name == "" {
		name = d.Serial
	}
	code, ticket := a.Server.Codes.Create(d.Serial, name)
	if err := a.USB.OpenPairing(ctx, d, identity.Fingerprint(a.Server.Cert), code, cfg.Name); err != nil {
		a.Server.Codes.Use(code)
		return err
	}
	say("Look at " + name + " and tap Pair.")
	select {
	case <-ticket.Done:
		say("Paired with " + name + ".")
		return nil
	case <-time.After(pairing.Lifetime):
		return errors.New("the pairing code expired. Start pairing again")
	case <-ctx.Done():
		return errors.New("Phone Deck was stopped")
	}
}
