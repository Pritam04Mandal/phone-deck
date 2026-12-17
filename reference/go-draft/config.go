package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"runtime"
	"strings"
)

// Action does one thing: exactly one of Open, URL, Hotkey, Run or Media is set.
type Action struct {
	Open   []string `json:"open,omitempty"`   // app names, first one found is started
	URL    string   `json:"url,omitempty"`    // web address
	Hotkey string   `json:"hotkey,omitempty"` // "mod+shift+s"; mod is Cmd on a Mac, Ctrl elsewhere
	Run    []string `json:"run,omitempty"`    // program and arguments, no shell
	Dir    string   `json:"dir,omitempty"`    // folder for Run
	Media  string   `json:"media,omitempty"`  // playpause, next, previous
}

type Key struct {
	ID      string `json:"-"`
	Label   string `json:"label"`
	Icon    string `json:"icon"`
	Color   string `json:"color"`
	Confirm bool   `json:"confirm,omitempty"`
	Action
	Windows *Action `json:"windows,omitempty"`
	Mac     *Action `json:"mac,omitempty"`
	Linux   *Action `json:"linux,omitempty"`
}

type Page struct {
	Name string `json:"name"`
	Keys []Key  `json:"keys"`
}

type Config struct {
	Name  string `json:"name"`
	Pages []Page `json:"pages"`
}

func (k Key) action() Action {
	var o *Action
	switch runtime.GOOS {
	case "windows":
		o = k.Windows
	case "darwin":
		o = k.Mac
	case "linux":
		o = k.Linux
	}
	if o != nil {
		return *o
	}
	return k.Action
}

func loadConfig(path string) (*Config, error) {
	b, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	var c Config
	dec := json.NewDecoder(strings.NewReader(string(b)))
	dec.DisallowUnknownFields() // a misspelt setting should say so
	if err := dec.Decode(&c); err != nil {
		return nil, err
	}
	if len(c.Pages) == 0 {
		return nil, errors.New("no pages")
	}
	if c.Name == "" {
		c.Name, _ = os.Hostname()
	}
	seen := map[string]int{}
	for p := range c.Pages {
		for i := range c.Pages[p].Keys {
			k := &c.Pages[p].Keys[i]
			a, n := k.action(), 0
			for _, set := range []bool{len(a.Open) > 0, a.URL != "", a.Hotkey != "", len(a.Run) > 0, a.Media != ""} {
				if set {
					n++
				}
			}
			if n != 1 {
				return nil, fmt.Errorf("key %q on page %q needs exactly one of open, url, hotkey, run or media", k.Label, c.Pages[p].Name)
			}
			if a.Hotkey != "" {
				if _, err := parseHotkey(a.Hotkey); err != nil {
					return nil, fmt.Errorf("key %q: %v", k.Label, err)
				}
			}
			// The id follows the names, so moving keys cannot make a stale phone press the wrong one.
			id := c.Pages[p].Name + "/" + k.Label
			seen[id]++
			if seen[id] > 1 {
				return nil, fmt.Errorf("page %q has two keys called %q", c.Pages[p].Name, k.Label)
			}
			k.ID = id
		}
	}
	return &c, nil
}

func (c *Config) find(id string) *Key {
	for p := range c.Pages {
		for i := range c.Pages[p].Keys {
			if c.Pages[p].Keys[i].ID == id {
				return &c.Pages[p].Keys[i]
			}
		}
	}
	return nil
}

const defaultConfig = `{
  "name": "",
  "pages": [
    { "name": "Dev", "keys": [
      { "label": "VS Code", "icon": "code", "color": "blue", "open": ["code", "codium"], "mac": { "open": ["Visual Studio Code"] } },
      { "label": "Terminal", "icon": "terminal", "color": "green",
        "open": ["konsole", "gnome-terminal", "kgx", "ptyxis", "xfce4-terminal", "alacritty", "kitty", "foot", "x-terminal-emulator", "xterm"],
        "mac": { "open": ["Terminal"] }, "windows": { "open": ["wt", "cmd"] } },
      { "label": "Browser", "icon": "globe", "color": "orange", "url": "https://www.google.com" },
      { "label": "Git pull", "icon": "git", "color": "pink", "run": ["git", "pull"], "dir": "CHANGE_ME" },
      { "label": "Screenshot", "icon": "screenshot", "color": "cyan", "hotkey": "printscreen",
        "mac": { "hotkey": "cmd+shift+4" }, "windows": { "hotkey": "win+shift+s" } },
      { "label": "Restart API", "icon": "restart", "color": "dark", "confirm": true, "run": ["podman", "restart", "CHANGE_ME"] }
    ] },
    { "name": "Media", "keys": [
      { "label": "Previous", "icon": "previous", "color": "blue", "media": "previous" },
      { "label": "Play", "icon": "play", "color": "green", "media": "playpause" },
      { "label": "Next", "icon": "next", "color": "orange", "media": "next" },
      { "label": "Full screen", "icon": "fullscreen", "color": "pink", "hotkey": "f11", "mac": { "hotkey": "ctrl+cmd+f" } },
      { "label": "YouTube", "icon": "video", "color": "cyan", "url": "https://www.youtube.com" },
      { "label": "Lock", "icon": "lock", "color": "dark", "confirm": true, "run": ["loginctl", "lock-session"],
        "mac": { "hotkey": "ctrl+cmd+q" }, "windows": { "run": ["rundll32.exe", "user32.dll,LockWorkStation"] } }
    ] },
    { "name": "Calls", "keys": [
      { "label": "Open Meet", "icon": "video", "color": "blue", "url": "https://meet.google.com" },
      { "label": "Meet mic", "icon": "mic", "color": "green", "hotkey": "mod+d" },
      { "label": "Meet camera", "icon": "camera", "color": "orange", "hotkey": "mod+e" },
      { "label": "Raise hand", "icon": "hand", "color": "pink", "hotkey": "ctrl+alt+h", "mac": { "hotkey": "ctrl+cmd+h" } },
      { "label": "Chat", "icon": "chat", "color": "cyan", "hotkey": "ctrl+alt+c", "mac": { "hotkey": "ctrl+cmd+c" } },
      { "label": "Close tab", "icon": "exit", "color": "dark", "confirm": true, "hotkey": "mod+w" }
    ] }
  ]
}
`
