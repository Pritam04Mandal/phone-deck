package platform

import (
	"errors"
	"os/exec"
	"strings"
	"syscall"
)

const (
	OSName = "macOS"
	OSKey  = "mac"
	ModKey = "super"
)

// Background does nothing here: only Windows opens console windows.
func Background(*exec.Cmd) {}

func Open(args []string, dir string) error {
	cmd := exec.Command(args[0], args[1:]...)
	cmd.SysProcAttr = &syscall.SysProcAttr{Setsid: true} // keeps running after the service stops
	return start(cmd, dir)
}

func OpenURL(url string) error { return Open([]string{"open", url}, "") }

// Phase 8 adds these. They need the Accessibility permission.
func SendKeys([]string, string) error { return errors.New("Hotkeys are not ready on Mac yet") }
func Media(string) error              { return errors.New("Media keys are not ready on Mac yet") }

func Decode(b []byte) string { return strings.ToValidUTF8(string(b), "?") }
