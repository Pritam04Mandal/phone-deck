// Package config reads config.json: the buttons and what each one does.
// Commands live only here. They are never sent to a phone.
package config

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"

	"phonedeck/service/internal/platform"
)

// Action does one thing: exactly one of Open or Run is set.
// Both are a program followed by its arguments, never a shell string.
type Action struct {
	Open []string `json:"open,omitempty"` // start it and leave it running
	Run  []string `json:"run,omitempty"`  // wait for it and report its last line
	Dir  string   `json:"dir,omitempty"`  // folder to start in
}

type Button struct {
	ID      string `json:"id"`
	Label   string `json:"label"`
	Icon    string `json:"icon"`
	Color   string `json:"color"`
	Confirm bool   `json:"confirm,omitempty"` // needs a second tap
	Action  Action `json:"action"`
}

type Page struct {
	Name    string   `json:"name"`
	Buttons []Button `json:"buttons"`
}

type Config struct {
	Version int    `json:"version"`
	Name    string `json:"name"` // empty means the computer's own name
	Pages   []Page `json:"pages"`
}

func path(dir string) string { return filepath.Join(dir, "config.json") }

// EnsureExists writes a starter config with one button if there is none.
func EnsureExists(dir string) error {
	if _, err := os.Stat(path(dir)); !errors.Is(err, fs.ErrNotExist) {
		return err
	}
	s := platform.SampleButton()
	b, err := json.MarshalIndent(Config{Version: 1, Pages: []Page{{Name: "Dev", Buttons: []Button{
		{ID: s.ID, Label: s.Label, Icon: "note", Color: "blue", Action: Action{Open: s.Open}},
	}}}}, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(path(dir), append(b, '\n'), 0o600)
}

func Load(dir string) (*Config, error) {
	b, err := os.ReadFile(path(dir))
	if err != nil {
		return nil, err
	}
	b = bytes.TrimPrefix(b, []byte("\xef\xbb\xbf")) // some Windows editors add this marker
	var c Config
	dec := json.NewDecoder(bytes.NewReader(b))
	dec.DisallowUnknownFields() // a misspelt setting should say so
	if err := dec.Decode(&c); err != nil {
		return nil, fmt.Errorf("config.json: %w", err)
	}
	if err := c.check(); err != nil {
		return nil, fmt.Errorf("config.json: %w", err)
	}
	if c.Name == "" {
		c.Name, _ = os.Hostname()
	}
	return &c, nil
}

func (c *Config) check() error {
	if c.Version != 1 {
		return fmt.Errorf("version %d is not supported", c.Version)
	}
	if len(c.Pages) == 0 {
		return errors.New("there are no pages")
	}
	seen := map[string]bool{}
	for _, p := range c.Pages {
		for _, b := range p.Buttons {
			if b.ID == "" || seen[b.ID] {
				return fmt.Errorf("button %q needs an id that no other button uses", b.Label)
			}
			seen[b.ID] = true
			if (len(b.Action.Open) > 0) == (len(b.Action.Run) > 0) {
				return fmt.Errorf("button %q needs exactly one of open or run", b.Label)
			}
		}
	}
	return nil
}

func (c *Config) Find(id string) *Button {
	for p := range c.Pages {
		for i := range c.Pages[p].Buttons {
			if c.Pages[p].Buttons[i].ID == id {
				return &c.Pages[p].Buttons[i]
			}
		}
	}
	return nil
}
