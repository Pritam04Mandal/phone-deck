// Package runner does what a button says.
package runner

import (
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"strings"
	"time"

	"phonedeck/service/internal/config"
	"phonedeck/service/internal/platform"
)

const limit = 2 * time.Minute

// Do performs the action and returns a short line for the phone to show.
func Do(a config.Action) (string, error) {
	if len(a.Open) > 0 {
		return "Opened", open(a.Open, a.Dir)
	}
	return run(a.Run, a.Dir)
}

func open(args []string, dir string) error {
	cmd := exec.Command(args[0], args[1:]...)
	cmd.Dir = dir
	platform.Detach(cmd)
	if err := cmd.Start(); err != nil {
		return plain(err, args[0])
	}
	go cmd.Wait()
	return nil
}

func run(args []string, dir string) (string, error) {
	ctx, cancel := context.WithTimeout(context.Background(), limit)
	defer cancel()
	cmd := exec.CommandContext(ctx, args[0], args[1:]...)
	cmd.Dir = dir
	cmd.WaitDelay = time.Second
	cmd.Env = append(os.Environ(), "GIT_TERMINAL_PROMPT=0")
	platform.Background(cmd)
	b, err := cmd.CombinedOutput()
	line := lastLine(string(b))
	if ctx.Err() != nil {
		return "", errors.New("Stopped after 2 minutes")
	}
	if err != nil {
		if line != "" {
			return "", errors.New(line)
		}
		return "", plain(err, args[0])
	}
	if line == "" {
		line = "Done"
	}
	return line, nil
}

func plain(err error, program string) error {
	if errors.Is(err, exec.ErrNotFound) || errors.Is(err, os.ErrNotExist) {
		return fmt.Errorf("%s was not found on this computer", program)
	}
	return err
}

func lastLine(s string) string {
	lines := strings.Split(strings.TrimSpace(s), "\n")
	r := []rune(strings.ToValidUTF8(strings.TrimSpace(lines[len(lines)-1]), "?"))
	if len(r) > 140 {
		r = append(r[:139], '…')
	}
	return string(r)
}
