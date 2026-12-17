package config

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"phonedeck/service/internal/platform"
)

func TestStarterCoversEveryKindOnEverySystem(t *testing.T) {
	dir := t.TempDir()
	if err := EnsureExists(dir); err != nil {
		t.Fatal(err)
	}
	c, err := Load(dir)
	if err != nil || c.Name == "" {
		t.Fatal(c, err)
	}
	for _, system := range []string{"windows", "mac", "linux"} {
		kinds, confirm := map[string]bool{}, false
		for _, p := range c.Pages {
			for _, b := range p.Buttons {
				a := b.on(system)
				if a == nil {
					t.Fatalf("%s does nothing on %s", b.Label, system)
				}
				kinds[a.Kind()] = true
				confirm = confirm || b.Confirm
			}
		}
		if len(kinds) != 5 || !confirm {
			t.Errorf("%s: %v, second tap %v", system, kinds, confirm)
		}
	}
}

func write(dir, s string) { os.WriteFile(filepath.Join(dir, "config.json"), []byte(s), 0o600) }

func TestMistakesAreFound(t *testing.T) {
	dir := t.TempDir()
	button := func(s string) string {
		return `{"version":1,"pages":[{"name":"P","buttons":[` + s + `]}]}`
	}
	for _, bad := range []string{
		`{`, `{"version":2,"pages":[{"name":"P"}]}`, `{"version":1,"pages":[]}`,
		`{"version":1,"pages":[{"name":"P","buttonz":[]}]}`,
		button(`{"id":"a"}`),
		button(`{"id":"a","action":{}}`),
		button(`{"action":{"run":["x"]}}`),
		button(`{"id":"a","action":{"run":["x"],"open":["x"]}}`),
		button(`{"id":"a","action":{"run":"one string"}}`),
		button(`{"id":"a","action":{"run":["x"]}},{"id":"a","action":{"run":["x"]}}`),
		button(`{"id":"a","action":{"url":"file:///c:/x"}}`),
		button(`{"id":"a","action":{"url":"javascript:alert(1)"}}`),
		button(`{"id":"a","action":{"hotkey":"ctrl+banana"}}`),
		button(`{"id":"a","action":{"media":"louder"}}`),
		button(`{"id":"a","action":{"hotkey":"f5","dir":"~"}}`),
		button(`{"id":"a","action":{"run":["x"]},"mac":{"hotkey":"nope"}}`),
		button(strings.TrimSuffix(strings.Repeat(`{"id":"a","action":{"run":["x"]}},`, 7), ",")),
	} {
		write(dir, bad)
		if _, err := Load(dir); err == nil {
			t.Errorf("accepted %s", bad)
		}
	}
}

func TestPerSystemActions(t *testing.T) {
	var b Button
	json.Unmarshal([]byte(`{"action":{"media":"next"},"mac":{"hotkey":"f5"}}`), &b)
	if b.on("windows").Kind() != "media" || b.on("linux").Kind() != "media" || b.on("mac").Kind() != "hotkey" {
		t.Error("the wrong action was chosen")
	}
	b.Action = nil
	if b.on("windows") != nil || b.on("mac") == nil {
		t.Error("a button for one system showed up on another")
	}
}

func TestReorderOnlyMovesButtons(t *testing.T) {
	dir := t.TempDir()
	other := "mac"
	if platform.OSKey == "mac" {
		other = "linux"
	}
	write(dir, `{"version":1,"name":"","pages":[{"name":"P","buttons":[
		{"id":"a","label":"A","action":{"url":"https://x.test/?a=1&b=2"}},
		{"id":"hidden","label":"H","`+other+`":{"run":["x"]}},
		{"id":"b","label":"B","confirm":true,"action":{"run":["y","z"]}}]}]}`)
	for _, bad := range [][]string{nil, {"a"}, {"a", "a"}, {"a", "hidden"}, {"a", "b", "c"}} {
		if Reorder(dir, 0, bad) == nil {
			t.Errorf("accepted %v", bad)
		}
	}
	if Reorder(dir, 1, []string{"a", "b"}) == nil || Reorder(dir, -1, nil) == nil {
		t.Error("accepted a page that is not there")
	}
	if err := Reorder(dir, 0, []string{"b", "a"}); err != nil {
		t.Fatal(err)
	}
	c, err := Load(dir)
	if err != nil {
		t.Fatal(err)
	}
	b := c.Pages[0].Buttons
	if b[0].ID != "b" || b[1].ID != "hidden" || b[2].ID != "a" || !b[0].Confirm || b[0].Action.Run[1] != "z" {
		t.Errorf("%+v", b)
	}
	raw, _ := os.ReadFile(filepath.Join(dir, "config.json"))
	if !strings.Contains(string(raw), "a=1&b=2") || !strings.Contains(string(raw), `"name": ""`) {
		t.Errorf("something else changed: %s", raw)
	}
}

func TestResetKeepsTheOldFile(t *testing.T) {
	dir := t.TempDir()
	write(dir, "my buttons")
	kept, err := Reset(dir)
	if err != nil {
		t.Fatal(err)
	}
	if b, _ := os.ReadFile(kept); string(b) != "my buttons" {
		t.Errorf("%s has %q", kept, b)
	}
	if _, err := Load(dir); err != nil {
		t.Error(err)
	}
}
