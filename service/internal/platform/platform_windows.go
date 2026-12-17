package platform

import (
	"os/exec"
	"syscall"
)

const createNoWindow = 0x08000000

// Background stops a console window from appearing. Programs with their own window still show it.
func Background(c *exec.Cmd) {
	c.SysProcAttr = &syscall.SysProcAttr{CreationFlags: createNoWindow}
}

// Detach prepares a program that should keep running after the service stops.
func Detach(c *exec.Cmd) { Background(c) }

func SampleButton() Sample {
	return Sample{ID: "notepad", Label: "Notepad", Open: []string{"notepad.exe"}}
}

const OSName = "Windows"
