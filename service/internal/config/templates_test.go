package config

import (
	"os"
	"testing"
)

func TestTemplates(t *testing.T) {
	for _, name := range Templates() {
		dir := t.TempDir()
		os.WriteFile(path(dir), []byte(`{"version":1,"pages":[{"name":"Mine","buttons":[{"id":"editor","label":"E","action":{"media":"mute"}}]}]}`), 0o600)
		before, _ := os.ReadFile(path(dir))
		added, kept, err := AddTemplate(dir, name)
		if err != nil || len(added) == 0 {
			t.Fatal(name, added, err)
		}
		if old, _ := os.ReadFile(kept); string(old) != string(before) {
			t.Error("the copy differs from the old file")
		}
		c, err := Load(dir)
		if err != nil {
			t.Fatal(err)
		}
		if i, _ := GetTemplate(name, "docker"); i.Title == "" || i.About == "" {
			t.Error(name, "has no title or description")
		}
		if c.Find("editor") == nil {
			t.Error("an old button is gone")
		}
		if _, _, err := AddTemplate(dir, name); err == nil {
			t.Error("added twice")
		}
	}
	// An id that is already taken gets a number.
	dir := t.TempDir()
	os.WriteFile(path(dir), []byte(`{"version":1,"pages":[{"name":"A","buttons":[{"id":"mic","label":"M","action":{"media":"mute"}}]}]}`), 0o600)
	if _, _, err := AddTemplate(dir, "gaming"); err != nil {
		t.Fatal(err)
	}
	c, _ := Load(dir)
	if b := c.Find("mic2"); b == nil || b.Action.Media != "micmute" || c.Find("mic").Label != "M" {
		t.Error("ids were mixed up")
	}
	if _, _, err := AddTemplate(dir, "../starter"); err == nil {
		t.Error("accepted a path")
	}
}
