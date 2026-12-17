package platform

import (
	"os/exec"
	"syscall"
)

// Background does nothing here: only Windows opens console windows.
func Background(c *exec.Cmd) {}

// Detach prepares a program that should keep running after the service stops.
func Detach(c *exec.Cmd) { c.SysProcAttr = &syscall.SysProcAttr{Setsid: true} }

func SampleButton() Sample {
	return Sample{ID: "files", Label: "Files", Open: []string{"xdg-open", "."}}
}

const OSName = "Linux"
