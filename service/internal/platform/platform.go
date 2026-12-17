// Package platform holds everything that differs between Windows, Mac and Linux.
//
// Each system's file provides the same names:
//
//	OSName, OSKey, ModKey
//	Background(cmd)          stop a console window from appearing
//	Open(args, dir)          start an app and leave it running
//	OpenURL(url)             open the default browser
//	SendKeys(mods, key)      press a hotkey
//	Media(name)              press a media key
//	Decode(bytes)            turn a program's output into text
package platform

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
)

// Names of modifiers and keys a hotkey can use.
var (
	Mods = set("ctrl", "alt", "shift", "super")
	Keys = set(
		"a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m",
		"n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z",
		"0", "1", "2", "3", "4", "5", "6", "7", "8", "9",
		"f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "f11", "f12",
		"enter", "esc", "tab", "space", "backspace", "delete", "insert",
		"up", "down", "left", "right", "home", "end", "pageup", "pagedown",
		"minus", "equal", "comma", "period", "slash", "backtick", "printscreen",
	)
	MediaKeys = set("playpause", "next", "previous", "volumeup", "volumedown", "mute", "micmute")
)

func set(names ...string) map[string]bool {
	m := map[string]bool{}
	for _, n := range names {
		m[n] = true
	}
	return m
}

// notFound is what the phone shows when a program is missing.
func notFound(program string) error {
	return fmt.Errorf("%s was not found on this computer", program)
}

func start(cmd *exec.Cmd, dir string) error {
	cmd.Dir = dir
	if err := cmd.Start(); err != nil {
		return Plain(err, cmd.Args[0])
	}
	go cmd.Wait()
	return nil
}

// Plain turns "not found" errors into something readable.
func Plain(err error, program string) error {
	if errors.Is(err, exec.ErrNotFound) || errors.Is(err, os.ErrNotExist) {
		return notFound(program)
	}
	return err
}
