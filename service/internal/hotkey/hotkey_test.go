package hotkey

import (
	"slices"
	"testing"

	"phonedeck/service/internal/platform"
)

func TestParse(t *testing.T) {
	for s, want := range map[string]Hotkey{
		"f5":              {nil, "f5"},
		"Ctrl + Shift+S":  {[]string{"ctrl", "shift"}, "s"},
		"win+option+1":    {[]string{"super", "alt"}, "1"},
		"mod+c":           {[]string{platform.ModKey}, "c"},
		"control+ctrl+up": {[]string{"ctrl"}, "up"},
	} {
		got, err := Parse(s)
		if err != nil || got.Key != want.Key || !slices.Equal(got.Mods, want.Mods) {
			t.Errorf("%q: %+v %v", s, got, err)
		}
	}
	for _, s := range []string{"", "+", "ctrl+", "ctrl", "ctrl+banana", "hyper+a", "a+b", "ctrl++"} {
		if h, err := Parse(s); err == nil {
			t.Errorf("accepted %q as %+v", s, h)
		}
	}
}
