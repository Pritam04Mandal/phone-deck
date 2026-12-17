package config

import (
	"os"
	"path/filepath"
	"testing"
)

func TestLoad(t *testing.T) {
	dir := t.TempDir()
	if err := EnsureExists(dir); err != nil {
		t.Fatal(err)
	}
	c, err := Load(dir)
	if err != nil || len(c.Pages) != 1 || len(c.Pages[0].Buttons) != 1 || c.Name == "" {
		t.Fatal(c, err)
	}
	for _, bad := range []string{
		`{`, `{"version":2,"pages":[{"name":"P"}]}`, `{"version":1,"pages":[]}`,
		`{"version":1,"pages":[{"name":"P","buttons":[{"id":"a","action":{}}]}]}`,
		`{"version":1,"pages":[{"name":"P","buttons":[{"id":"a","action":{"run":["x"],"open":["x"]}}]}]}`,
		`{"version":1,"pages":[{"name":"P","buttons":[{"id":"a","action":{"run":"one string"}}]}]}`,
		`{"version":1,"pages":[{"name":"P","buttons":[{"id":"a","action":{"run":["x"]}},{"id":"a","action":{"run":["x"]}}]}]}`,
		`{"version":1,"pages":[{"name":"P","buttonz":[]}]}`,
	} {
		os.WriteFile(filepath.Join(dir, "config.json"), []byte(bad), 0o600)
		if _, err := Load(dir); err == nil {
			t.Errorf("accepted %s", bad)
		}
	}
}
