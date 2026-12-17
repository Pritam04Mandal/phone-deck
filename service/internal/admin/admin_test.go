package admin

import (
	"context"
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"phonedeck/service/internal/activity"
	"phonedeck/service/internal/config"
	"phonedeck/service/internal/control"
	"phonedeck/service/internal/pairing"
	"phonedeck/service/internal/phones"
	"phonedeck/service/internal/runner"
	"phonedeck/service/internal/server"
	"phonedeck/service/internal/usb"
)

const start = `{"version":1,"name":"","pages":[{"name":"Dev","buttons":[
	{"id":"a","label":"A","icon":"note","color":"blue","action":{"run":["one"]}}]}]}`

type desk struct {
	*Admin
	t   *testing.T
	dir string
	ran []config.Action
}

func newDesk(t *testing.T) *desk {
	dir := t.TempDir()
	os.WriteFile(filepath.Join(dir, "config.json"), []byte(start), 0o600)
	store, err := phones.Open(dir)
	if err != nil {
		t.Fatal(err)
	}
	d := &desk{t: t, dir: dir}
	d.Admin = &Admin{Version: "test", USB: &usb.Watcher{}, Quit: func() {}, Server: &server.Server{
		Dir: dir, Phones: store, Codes: pairing.New(), Log: activity.Open(dir),
		Do: func(a config.Action) (runner.Result, error) {
			d.ran = append(d.ran, a)
			return runner.Result{Line: "done"}, nil
		},
	}}
	return d
}

func (d *desk) ask(cmd, arg string, body any) ([]control.Reply, error) {
	d.t.Helper()
	raw, _ := json.Marshal(body)
	var got []control.Reply
	err := d.Handle(context.Background(), control.Request{Cmd: cmd, Arg: arg, Body: raw}, func(r control.Reply) { got = append(got, r) })
	return got, err
}

func (d *desk) state() State {
	d.t.Helper()
	got, err := d.ask("state", "", nil)
	if err != nil || len(got) != 1 {
		d.t.Fatalf("state: %v %v", got, err)
	}
	return got[0].Data.(State)
}

func TestSavingButtons(t *testing.T) {
	d := newDesk(t)
	e := *d.state().Config
	e.Name = "Desk"
	e.Pages[0].Buttons[0].Label = "Renamed"
	if _, err := d.ask("save", "", e); err != nil {
		t.Fatal(err)
	}
	st := d.state()
	if st.Host != "Desk" || st.Config.Pages[0].Buttons[0].Label != "Renamed" {
		t.Fatalf("not saved: %+v", st.Config)
	}
	if b, _ := os.ReadFile(filepath.Join(d.dir, "config.previous.json")); string(b) != start {
		t.Fatal("the version before was not kept")
	}
	// e still carries the old revision, as a second window would.
	if _, err := d.ask("save", "", e); err != config.ErrChanged {
		t.Fatalf("an old copy was saved over a newer one: %v", err)
	}
}

func TestBadButtonsAreNotSaved(t *testing.T) {
	for name, spoil := range map[string]func(*config.Edit){
		"no page name":   func(e *config.Edit) { e.Pages[0].Name = " " },
		"no button name": func(e *config.Edit) { e.Pages[0].Buttons[0].Label = "" },
		"no action":      func(e *config.Edit) { e.Pages[0].Buttons[0].Action = nil },
		"bad address":    func(e *config.Edit) { e.Pages[0].Buttons[0].Action = &config.Action{URL: "file:///c:/"} },
		"no pages":       func(e *config.Edit) { e.Pages = nil },
		"same id twice":  func(e *config.Edit) { e.Pages = append(e.Pages, e.Pages[0]) },
	} {
		d := newDesk(t)
		e := *d.state().Config
		spoil(&e)
		if _, err := d.ask("save", "", e); err == nil {
			t.Errorf("%s: saved", name)
		}
		if b, _ := os.ReadFile(filepath.Join(d.dir, "config.json")); string(b) != start {
			t.Errorf("%s: the file changed", name)
		}
	}
}

func TestTrying(t *testing.T) {
	d := newDesk(t)
	got, err := d.ask("try", "", config.Action{Run: []string{"git", "pull"}})
	if err != nil || !got[0].Data.(Outcome).OK || len(d.ran) != 1 {
		t.Fatalf("%v %v", got, err)
	}
	if _, err := d.ask("try", "", config.Action{}); err == nil || len(d.ran) != 1 {
		t.Fatal("an empty action was tried")
	}
}

func TestPhonesAndPause(t *testing.T) {
	d := newDesk(t)
	d.Server.Phones.Add("One", "s1")
	d.Server.Phones.Add("Two", "s2")
	st := d.state()
	if len(st.Phones) != 2 || st.Phones[0].Connected {
		t.Fatalf("%+v", st.Phones)
	}
	if b, _ := json.Marshal(st); strings.Contains(strings.ToLower(string(b)), "hash") {
		t.Fatal("the window was given a key hash")
	}
	if _, err := d.ask("remove", st.Phones[0].ID, nil); err != nil || len(d.state().Phones) != 1 {
		t.Fatal("not removed", err)
	}
	if _, err := d.ask("remove-all", "", nil); err != nil || len(d.state().Phones) != 0 {
		t.Fatal("not all removed", err)
	}
	d.ask("pause", "on", nil)
	if !d.state().Paused {
		t.Fatal("not paused")
	}
	d.ask("pause", "off", nil)
	if d.state().Paused {
		t.Fatal("still paused")
	}
	if _, err := d.ask("pair", "", nil); err == nil {
		t.Fatal("paired without a phone")
	}
}

func TestTemplatesAndActivity(t *testing.T) {
	d := newDesk(t)
	got, err := d.ask("templates", "", nil)
	if err != nil || len(got[0].Data.([]config.Template)) != len(config.Templates()) {
		t.Fatalf("%v %v", got, err)
	}
	d.Server.Log.Add(activity.Entry{Time: time.Now(), Button: "A", OK: true})
	got, _ = d.ask("activity", "", nil)
	if len(got[0].Data.([]activity.Entry)) != 1 {
		t.Fatalf("%v", got)
	}
	if _, err := d.ask("clear-activity", "", nil); err != nil {
		t.Fatal(err)
	}
	got, _ = d.ask("activity", "", nil)
	if len(got[0].Data.([]activity.Entry)) != 0 {
		t.Fatalf("%v", got)
	}
}
