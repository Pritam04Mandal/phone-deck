package runner

import (
	"testing"

	"phonedeck/service/internal/config"
)

func TestRun(t *testing.T) {
	if line, err := Do(config.Action{Run: []string{"go", "env", "GOOS"}}); err != nil || line == "" {
		t.Error(line, err)
	}
	// Arguments are passed as they are. No shell gets to read them.
	if line, _ := Do(config.Action{Run: []string{"go", "env", "GOOS&&echo hacked"}}); line == "hacked" {
		t.Error("a shell read the arguments")
	}
	for _, a := range []config.Action{{Run: []string{"no-such-program-x"}}, {Open: []string{"no-such-program-x"}}, {Run: []string{"go", "nonsense"}}} {
		if _, err := Do(a); err == nil {
			t.Errorf("%v should fail", a)
		}
	}
}
