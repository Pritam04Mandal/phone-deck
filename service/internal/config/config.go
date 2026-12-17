// Package config reads config.json: the buttons and what each one does.
// Actions live only here. They are never sent to a phone.
package config

import (
	"bytes"
	_ "embed"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"time"

	"phonedeck/service/internal/hotkey"
	"phonedeck/service/internal/platform"
)

// changing is held while the file is read, changed and written back.
var changing sync.Mutex

// PageSize is how many buttons fit on one page of the phone.
const PageSize = 6

// Engines run containers. Both understand the same commands. On some systems "docker" is another name for Podman.
var Engines = []string{"podman", "docker"}

var errHidden = errors.New("At least one page has to stay on the phone")

//go:embed starter.json
var starter []byte

// Action does one thing: exactly one of Open, URL, Hotkey, Run, Media or Screenshot is set.
type Action struct {
	Open       []string `json:"open,omitempty"`       // an app and its arguments. Started and left running
	URL        string   `json:"url,omitempty"`        // a web address
	Hotkey     string   `json:"hotkey,omitempty"`     // such as "mod+shift+s". mod is Cmd on a Mac, Ctrl elsewhere
	Run        []string `json:"run,omitempty"`        // a program and its arguments, never a shell string
	Media      string   `json:"media,omitempty"`      // playpause, next, previous, volumeup, volumedown, mute, micmute
	Screenshot string   `json:"screenshot,omitempty"` // screen, all or window. Saved as a file and copied
	Dir        string   `json:"dir,omitempty"`        // folder for Open or Run. "~" is the home folder
}

type Button struct {
	ID      string  `json:"id"`
	Label   string  `json:"label"`
	Icon    string  `json:"icon"`
	Color   string  `json:"color"`
	Confirm bool    `json:"confirm,omitempty"` // needs a second tap
	Action  *Action `json:"action,omitempty"`  // used on any system without its own action below
	Windows *Action `json:"windows,omitempty"`
	Mac     *Action `json:"mac,omitempty"`
	Linux   *Action `json:"linux,omitempty"`
}

type Page struct {
	Name    string   `json:"name"`
	Hidden  bool     `json:"hidden,omitempty"` // kept here, but not on the phones
	Buttons []Button `json:"buttons"`
}

type Config struct {
	Version int    `json:"version"`
	Name    string `json:"name"` // empty means the computer's own name
	Pages   []Page `json:"pages"`
	// WorkWhenLocked lets buttons run while this computer is locked.
	WorkWhenLocked bool `json:"workWhenLocked,omitempty"`
	// Screenshots is the folder for them. Empty means the one this system uses.
	Screenshots string `json:"screenshots,omitempty"`
	// Containers is podman or docker. Empty means whichever answers first.
	Containers string `json:"containers,omitempty"`
}

// Kind names the one thing the action does, or "" if it is empty or does several.
func (a Action) Kind() string {
	kind := ""
	for _, k := range []struct {
		name string
		set  bool
	}{
		{"open", len(a.Open) > 0}, {"url", a.URL != ""}, {"hotkey", a.Hotkey != ""},
		{"run", len(a.Run) > 0}, {"media", a.Media != ""}, {"screenshot", a.Screenshot != ""},
	} {
		if !k.set {
			continue
		}
		if kind != "" {
			return ""
		}
		kind = k.name
	}
	return kind
}

func (a Action) check() error {
	kind := a.Kind()
	switch kind {
	case "":
		return errors.New("needs exactly one of open, url, hotkey, run, media or screenshot")
	case "url":
		u, err := url.Parse(a.URL)
		if err != nil || u.Host == "" || (u.Scheme != "http" && u.Scheme != "https") {
			return errors.New("needs a url that starts with http:// or https://")
		}
	case "hotkey":
		if _, err := hotkey.Parse(a.Hotkey); err != nil {
			return err
		}
	case "media":
		if !platform.MediaKeys[a.Media] {
			return fmt.Errorf("has an unknown media key %q", a.Media)
		}
	case "screenshot":
		if !platform.Screenshots[a.Screenshot] {
			return fmt.Errorf("has an unknown screenshot %q", a.Screenshot)
		}
	}
	if a.Dir != "" && kind != "open" && kind != "run" {
		return errors.New("can only use dir with open or run")
	}
	return nil
}

// Here returns what the button does on this system, or nil if it is meant for others.
func (b Button) Here() *Action { return b.on(platform.OSKey) }

func (b Button) on(system string) *Action {
	if own := map[string]*Action{"windows": b.Windows, "mac": b.Mac, "linux": b.Linux}[system]; own != nil {
		return own
	}
	return b.Action
}

func path(dir string) string { return filepath.Join(dir, "config.json") }

// EnsureExists writes the starter buttons if there is no config yet.
func EnsureExists(dir string) error {
	if _, err := os.Stat(path(dir)); !errors.Is(err, fs.ErrNotExist) {
		return err
	}
	return os.WriteFile(path(dir), starter, 0o600)
}

// Reset puts the starter buttons back. The old file is kept, and its name is returned.
func Reset(dir string) (kept string, err error) {
	old := path(dir)
	if _, err := os.Stat(old); err == nil {
		kept = filepath.Join(dir, "config.before-"+time.Now().Format("2006-01-02-150405")+".json")
		if err := os.Rename(old, kept); err != nil {
			return "", err
		}
	}
	return kept, EnsureExists(dir)
}

// Changed returns when config.json was last written.
func Changed(dir string) time.Time {
	i, err := os.Stat(path(dir))
	if err != nil {
		return time.Time{}
	}
	return i.ModTime()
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
	if !slices.ContainsFunc(c.Pages, func(p Page) bool { return !p.Hidden }) {
		return errHidden
	}
	if c.Containers != "" && !slices.Contains(Engines, c.Containers) {
		return fmt.Errorf("containers can be podman or docker, not %q", c.Containers)
	}
	seen := map[string]bool{}
	for _, p := range c.Pages {
		if len(p.Buttons) > PageSize {
			return fmt.Errorf("page %q has %d buttons, and a page holds %d", p.Name, len(p.Buttons), PageSize)
		}
		for _, b := range p.Buttons {
			if b.ID == "" || seen[b.ID] {
				return fmt.Errorf("button %q needs an id that no other button uses", b.Label)
			}
			seen[b.ID] = true
			any := false
			for _, a := range []*Action{b.Action, b.Windows, b.Mac, b.Linux} {
				if a == nil {
					continue
				}
				any = true
				if err := a.check(); err != nil {
					return fmt.Errorf("button %q %w", b.Label, err)
				}
			}
			if !any {
				return fmt.Errorf("button %q has no action", b.Label)
			}
		}
	}
	return nil
}

// Reorder changes the order of the buttons this system shows on one page, and nothing else.
// The page is counted as the phone does, without hidden ones.
// ids must be exactly those buttons. Buttons meant for other systems keep their places.
func Reorder(dir string, page int, ids []string) error {
	changing.Lock()
	defer changing.Unlock()
	c, _, err := read(dir)
	if err != nil {
		return err
	}
	var shownPages []int
	for i, p := range c.Pages {
		if !p.Hidden {
			shownPages = append(shownPages, i)
		}
	}
	if page < 0 || page >= len(shownPages) {
		return errors.New("that page is gone")
	}
	buttons := c.Pages[shownPages[page]].Buttons
	shown := map[string]Button{}
	for _, b := range buttons {
		if b.Here() != nil {
			shown[b.ID] = b
		}
	}
	if len(ids) != len(shown) {
		return errors.New("the buttons have changed")
	}
	next := 0
	for i := range buttons {
		if buttons[i].Here() == nil {
			continue
		}
		b, ok := shown[ids[next]]
		if !ok {
			return errors.New("the buttons have changed")
		}
		delete(shown, b.ID) // so an id sent twice is refused
		buttons[i] = b
		next++
	}
	return save(dir, c)
}

// read returns the file as it is, without the name that Load fills in, and its exact contents.
func read(dir string) (c Config, was []byte, err error) {
	if was, err = os.ReadFile(path(dir)); err != nil {
		return c, nil, err
	}
	if _, err = Load(dir); err != nil {
		return c, nil, err
	}
	err = json.Unmarshal(bytes.TrimPrefix(was, []byte("\xef\xbb\xbf")), &c)
	return c, was, err
}

// save checks the config and replaces the file in one step.
func save(dir string, c Config) error {
	if err := c.check(); err != nil {
		return err
	}
	var out bytes.Buffer
	enc := json.NewEncoder(&out)
	enc.SetEscapeHTML(false)
	enc.SetIndent("", "  ")
	if err := enc.Encode(c); err != nil {
		return err
	}
	tmp := path(dir) + ".new"
	if err := os.WriteFile(tmp, out.Bytes(), 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, path(dir))
}

// Find returns a button that phones can see.
func (c *Config) Find(id string) *Button {
	for p := range c.Pages {
		if c.Pages[p].Hidden {
			continue
		}
		for i := range c.Pages[p].Buttons {
			if c.Pages[p].Buttons[i].ID == id {
				return &c.Pages[p].Buttons[i]
			}
		}
	}
	return nil
}

// Engine is the container program that new buttons use.
func (c *Config) Engine() string {
	if c.Containers != "" {
		return c.Containers
	}
	for _, e := range Engines {
		if _, err := exec.LookPath(e); err == nil {
			return e
		}
	}
	return Engines[0]
}

// ScreenshotFolder is where screenshots are saved.
func (c *Config) ScreenshotFolder() (string, error) {
	if c.Screenshots == "" {
		return platform.ScreenshotFolder()
	}
	return Expand(c.Screenshots)
}

// Expand replaces "~" at the start of a folder with the home folder.
func Expand(dir string) (string, error) {
	if dir != "~" && !strings.HasPrefix(dir, "~/") && !strings.HasPrefix(dir, `~\`) {
		return dir, nil
	}
	home, err := os.UserHomeDir()
	return filepath.Join(home, dir[1:]), err
}

// Upgrade replaces the "Fail demo" button that version 0.1 started with, unless it was changed. It only showed what
// an error looks like, and nobody could tell. The old file is kept.
func Upgrade(dir string) error {
	changing.Lock()
	defer changing.Unlock()
	c, was, err := read(dir)
	if err != nil {
		return err
	}
	var first Config
	if err := json.Unmarshal(starter, &first); err != nil {
		return err
	}
	found := false
	for _, p := range c.Pages {
		for i, b := range p.Buttons {
			old := b.Label == "Fail demo" && b.Action != nil && slices.Equal(b.Action.Run, []string{"git", "no-such-command"}) &&
				b.Windows == nil && b.Mac == nil && b.Linux == nil
			if new := first.Find("tasks"); old && new != nil {
				p.Buttons[i] = *new
				p.Buttons[i].ID = b.ID
				found = true
			}
		}
	}
	if !found {
		return nil
	}
	if err := os.WriteFile(filepath.Join(dir, "config.previous.json"), was, 0o600); err != nil {
		return err
	}
	return save(dir, c)
}
