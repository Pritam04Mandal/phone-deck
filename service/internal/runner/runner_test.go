package runner

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"phonedeck/service/internal/config"
)

func TestRun(t *testing.T) {
	if r, err := Do(config.Action{Run: []string{"go", "env", "GOOS"}}, ""); err != nil || r.Line == "" || r.Output == "" {
		t.Error(r, err)
	}
	// Arguments are passed as they are. No shell gets to read them.
	if r, _ := Do(config.Action{Run: []string{"go", "env", "GOOS&&echo hacked"}}, ""); r.Line == "hacked" {
		t.Error("a shell read the arguments")
	}
	r, err := Do(config.Action{Run: []string{"go", "nonsense"}}, "")
	if err == nil || !strings.Contains(r.Output, "nonsense") {
		t.Error("a failed command should keep its output", r, err)
	}
	for _, a := range []config.Action{
		{},
		{Run: []string{"no-such-program-x"}},
		{Open: []string{"no-such-program-x"}},
		{Run: []string{"go", "version"}, Dir: "/no/such/folder"},
	} {
		if _, err := Do(a, ""); err == nil {
			t.Errorf("%+v should fail", a)
		}
	}
}

func TestRunUsesTheFolder(t *testing.T) {
	dir := t.TempDir()
	os.WriteFile(filepath.Join(dir, "go.mod"), []byte("module found.me\n"), 0o600)
	r, err := Do(config.Action{Run: []string{"go", "list", "-m"}, Dir: dir}, "")
	if err != nil || r.Line != "found.me" {
		t.Error(r, err)
	}
	home, _ := os.UserHomeDir()
	if d, err := folder("~"); err != nil || d != home {
		t.Error(d, err)
	}
}

func TestClean(t *testing.T) {
	for in, want := range map[string]string{
		"a\r\nb\r\n":               "a\nb",
		"\x1b[31mred\x1b[0m\n":     "red",
		"10%\r50%\r100%\nok":       "100%\nok",
		"\n\n  indented\n\n":       "  indented",
		"\x1b]0;title\x07text\x00": "text",
	} {
		if got := clean([]byte(in)); got != want {
			t.Errorf("%q: got %q, want %q", in, got, want)
		}
	}
	var long tail
	for range 5000 {
		long.Write([]byte("0123456789\n"))
	}
	s := clean(long.b)
	if len(s) > keepOutput || !strings.HasPrefix(s, "0123") {
		t.Error(len(s), s[:10])
	}
}
