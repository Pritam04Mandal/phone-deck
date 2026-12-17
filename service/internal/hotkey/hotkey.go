// Package hotkey reads hotkeys written like "mod+shift+s".
package hotkey

import (
	"fmt"
	"slices"
	"strings"

	"phonedeck/service/internal/platform"
)

type Hotkey struct {
	Mods []string
	Key  string
}

// "mod" is Cmd on a Mac and Ctrl elsewhere, so one hotkey can suit every system.
var aliases = map[string]string{
	"mod": platform.ModKey, "control": "ctrl", "option": "alt",
	"cmd": "super", "win": "super", "meta": "super",
}

func Parse(s string) (Hotkey, error) {
	var h Hotkey
	parts := strings.Split(strings.ToLower(strings.ReplaceAll(s, " ", "")), "+")
	for _, p := range parts[:len(parts)-1] {
		if a, ok := aliases[p]; ok {
			p = a
		}
		if !platform.Mods[p] {
			return h, fmt.Errorf("unknown modifier %q in hotkey %q", p, s)
		}
		if !slices.Contains(h.Mods, p) {
			h.Mods = append(h.Mods, p)
		}
	}
	h.Key = parts[len(parts)-1]
	if !platform.Keys[h.Key] {
		return h, fmt.Errorf("unknown key %q in hotkey %q", h.Key, s)
	}
	return h, nil
}
