// Package runner does what a button says.
package runner

import (
	"context"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	"phonedeck/service/internal/config"
	"phonedeck/service/internal/hotkey"
	"phonedeck/service/internal/platform"
)

const (
	limit      = 2 * time.Minute
	keepOutput = 8 << 10 // the end of the output matters most, and the phone has a small screen
)

// Result is what the phone may show. It never includes the command.
type Result struct {
	Line   string // one short line
	Output string // what the program printed, if it was a command
}

// Do performs the action.
func Do(a config.Action) (Result, error) {
	switch a.Kind() {
	case "open":
		dir, err := folder(a.Dir)
		if err != nil {
			return Result{}, err
		}
		return Result{Line: "Opened"}, platform.Open(a.Open, dir)
	case "url":
		return Result{Line: "Opened"}, platform.OpenURL(a.URL)
	case "hotkey":
		h, err := hotkey.Parse(a.Hotkey)
		if err != nil {
			return Result{}, err
		}
		return Result{Line: "Sent"}, platform.SendKeys(h.Mods, h.Key)
	case "media":
		if a.Media == "micmute" {
			return toggleMic()
		}
		return Result{Line: "Sent"}, platform.Media(a.Media)
	case "run":
		return run(a.Run, a.Dir)
	}
	return Result{}, errors.New("This button has no action")
}

// toggleMic is here and not a key press, because keyboards have no common key for it.
func toggleMic() (Result, error) {
	muted, err := platform.Mic()
	if err != nil {
		return Result{}, err
	}
	if err := platform.SetMic(!muted); err != nil {
		return Result{}, err
	}
	if muted {
		return Result{Line: "Mic is live"}, nil
	}
	return Result{Line: "Mic is muted"}, nil
}

// folder expands "~" and checks that the folder exists, so the error names the folder and not the program.
func folder(dir string) (string, error) {
	if dir == "" {
		return "", nil
	}
	if dir == "~" || strings.HasPrefix(dir, "~/") || strings.HasPrefix(dir, `~\`) {
		home, err := os.UserHomeDir()
		if err != nil {
			return "", err
		}
		dir = filepath.Join(home, dir[1:])
	}
	if i, err := os.Stat(dir); err != nil || !i.IsDir() {
		return "", errors.New("The folder for this button does not exist")
	}
	return dir, nil
}

// tail keeps only the last part of what is written to it.
type tail struct{ b []byte }

func (t *tail) Write(p []byte) (int, error) {
	t.b = append(t.b, p...)
	if len(t.b) > 2*keepOutput {
		t.b = append([]byte(nil), t.b[len(t.b)-keepOutput:]...)
	}
	return len(p), nil
}

func run(args []string, dir string) (Result, error) {
	dir, err := folder(dir)
	if err != nil {
		return Result{}, err
	}
	ctx, cancel := context.WithTimeout(context.Background(), limit)
	defer cancel()
	var out tail
	cmd := exec.CommandContext(ctx, args[0], args[1:]...)
	cmd.Dir = dir
	cmd.Stdout, cmd.Stderr = &out, &out // the same writer, so Go never writes to it from two places at once
	cmd.WaitDelay = time.Second
	cmd.Env = append(os.Environ(), "GIT_TERMINAL_PROMPT=0")
	platform.Background(cmd)
	err = cmd.Run()

	text := clean(out.b)
	r := Result{Line: lastLine(text), Output: text}
	switch {
	case ctx.Err() != nil:
		return r, errors.New("Stopped after 2 minutes")
	case errors.Is(err, exec.ErrWaitDelay):
		// The program finished, but something it started is still running.
	case err != nil:
		if r.Line != "" {
			return r, errors.New(r.Line)
		}
		return r, platform.Plain(err, args[0])
	}
	if r.Line == "" {
		r.Line = "Done"
	}
	return r, nil
}

// Colour codes and other terminal controls.
var controls = regexp.MustCompile(`\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b\][^\x07\x1b]*(\x07|\x1b\\)|[\x00-\x08\x0b\x0c\x0e-\x1f]`)

func clean(b []byte) string {
	if len(b) > keepOutput {
		b = b[len(b)-keepOutput:]
		if i := strings.IndexByte(string(b), '\n'); i >= 0 {
			b = b[i+1:] // start on a whole line
		}
	}
	s := controls.ReplaceAllString(platform.Decode(b), "")
	lines := strings.Split(strings.ReplaceAll(s, "\r\n", "\n"), "\n")
	for i, l := range lines {
		l = strings.TrimRight(l, "\r ")
		// Progress bars redraw a line with a carriage return. Keep the final version.
		lines[i] = l[strings.LastIndexByte(l, '\r')+1:]
	}
	return strings.Trim(strings.Join(lines, "\n"), "\n")
}

func lastLine(s string) string {
	s = strings.TrimSpace(s)
	r := []rune(strings.TrimSpace(s[strings.LastIndexByte(s, '\n')+1:]))
	if len(r) > 140 {
		r = append(r[:139], '…')
	}
	return string(r)
}
