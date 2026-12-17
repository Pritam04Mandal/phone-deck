package main

import (
	"context"
	"errors"
	"fmt"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

const placeholder = "CHANGE_ME"

func perform(a Action) (string, error) {
	switch {
	case len(a.Open) > 0:
		return "", openApp(a.Open)
	case a.URL != "":
		u, err := url.Parse(a.URL)
		if err != nil || (u.Scheme != "http" && u.Scheme != "https") {
			return "", errors.New("url must start with http:// or https://")
		}
		return "", openURL(a.URL)
	case a.Hotkey != "":
		c, err := parseHotkey(a.Hotkey)
		if err != nil {
			return "", err
		}
		return "", sendKeys(c)
	case a.Media != "":
		if a.Media != "playpause" && a.Media != "next" && a.Media != "previous" {
			return "", fmt.Errorf("unknown media action %q", a.Media)
		}
		return "", mediaKey(a.Media)
	case len(a.Run) > 0:
		return runCommand(a.Run, a.Dir)
	}
	return "", errors.New("this key has no action")
}

func runCommand(args []string, dir string) (string, error) {
	for _, s := range append([]string{dir}, args...) {
		if s == placeholder {
			return "", errors.New("Set this key up in config.json first")
		}
	}
	if dir == "~" || strings.HasPrefix(dir, "~/") {
		home, err := os.UserHomeDir()
		if err != nil {
			return "", err
		}
		dir = filepath.Join(home, dir[1:])
	}
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
	defer cancel()
	cmd := exec.CommandContext(ctx, args[0], args[1:]...)
	cmd.Dir = dir
	cmd.WaitDelay = time.Second
	cmd.Env = append(os.Environ(), "GIT_TERMINAL_PROMPT=0")
	hideWindow(cmd)
	b, err := cmd.CombinedOutput()
	line := lastLine(string(b))
	if ctx.Err() != nil {
		return "", errors.New("Stopped after 2 minutes")
	}
	if err != nil {
		if line == "" {
			line = err.Error()
		}
		return "", errors.New(line)
	}
	return line, nil
}

func lastLine(s string) string {
	lines := strings.Split(strings.TrimSpace(s), "\n")
	r := []rune(strings.TrimSpace(lines[len(lines)-1]))
	if len(r) > 140 {
		r = append(r[:139], '…')
	}
	return string(r)
}

// output runs a short helper program and returns what it printed.
func output(name string, args ...string) (string, error) {
	ctx, cancel := context.WithTimeout(context.Background(), 4*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, name, args...)
	cmd.WaitDelay = time.Second
	hideWindow(cmd)
	b, err := cmd.CombinedOutput()
	s := strings.TrimSpace(string(b))
	if err != nil && s != "" {
		return "", errors.New(lastLine(s))
	}
	return s, err
}

func has(name string) bool { _, err := exec.LookPath(name); return err == nil }
