package claude

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestRead(t *testing.T) {
	for in, want := range map[string]News{
		`{"hook_event_name":"Stop","cwd":"C:\\code\\my app","last_assistant_message":"\n## All **done** with [the file](a.go)\nMore"}`: {"done", "Claude finished in my app", "All done with the file"},
		`{"hook_event_name":"Stop"}`:                                                  {"done", "Claude finished", ""},
		`{"hook_event_name":"StopFailure","cwd":"/a/b"}`:                              {"failed", "Claude stopped in b", "Something went wrong. Look at the computer"},
		`{"hook_event_name":"Notification","cwd":"/a/b","message":"May I use Bash?"}`: {"ask", "Claude needs you in b", "May I use Bash?"},
	} {
		if n, ok, err := Read(strings.NewReader(in)); !ok || err != nil || n != want {
			t.Errorf("%s: %+v %v %v", in, n, ok, err)
		}
	}
	if _, ok, err := Read(strings.NewReader(`{"hook_event_name":"PreToolUse"}`)); ok || err != nil {
		t.Error("showed something else")
	}
	if _, _, err := Read(strings.NewReader("hello")); err == nil {
		t.Error("accepted text")
	}
	if n, _, _ := Read(strings.NewReader(`{"hook_event_name":"Stop","last_assistant_message":"` + strings.Repeat("é", 999) + `"}`)); len([]rune(n.Line)) != maxLine {
		t.Error(len(n.Line))
	}
}

const theirs = `{
  "zebra": 12345678901234567890,
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "say \"a\" > b && c"
          }
        ]
      }
    ]
  },
  "apple": true
}
`

func TestSettingsStayAsTheyWere(t *testing.T) {
	dir := t.TempDir()
	h := Hooks{File: filepath.Join(dir, "settings.json"), Backup: filepath.Join(dir, "before.json"), Exe: `C:\a b\phonedeck.exe`, Args: []string{"claude"}}
	os.WriteFile(h.File, []byte(theirs), 0o600)
	if h.On() {
		t.Error("on before it was turned on")
	}
	for range 2 { // twice does not add it twice
		if err := h.Set(true); err != nil || !h.On() {
			t.Fatal(err)
		}
	}
	b, _ := os.ReadFile(h.File)
	if n := strings.Count(string(b), "phonedeck.exe"); n != len(events) || !strings.Contains(string(b), `say \"a\" > b && c`) {
		t.Errorf("%d times in %s", n, b)
	}
	moved := h
	moved.Exe = `D:\phonedeck.exe`
	if moved.On() {
		t.Error("another copy of the program counts as this one")
	}
	if err := moved.Set(true); err != nil || h.On() || !moved.On() {
		t.Error("the old copy is still there", err)
	}
	if err := h.Set(false); err != nil {
		t.Fatal(err)
	}
	if b, _ = os.ReadFile(h.File); string(b) != theirs {
		t.Errorf("not as it was: %s", b)
	}
}

func TestSettingsThatAreNewOrDamaged(t *testing.T) {
	dir := t.TempDir()
	h := Hooks{File: filepath.Join(dir, "settings.json"), Backup: filepath.Join(dir, "before.json"), Exe: "/x/phonedeck", Args: []string{"claude"}}
	if err := h.Set(true); err != nil || !h.On() {
		t.Fatal(err)
	}
	for _, bad := range []string{`{"a":1 // note`, `[]`, `{"hooks":[]}`, `{"hooks":{"Stop":{}}}`} {
		os.WriteFile(h.File, []byte(bad), 0o600)
		if h.Set(true) == nil {
			t.Error("accepted", bad)
		}
		if b, _ := os.ReadFile(h.File); string(b) != bad {
			t.Error("changed", bad)
		}
	}
}
