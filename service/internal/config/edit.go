package config

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

// Edit is everything the desktop window can change in config.json.
type Edit struct {
	Revision string `json:"revision"` // the version the window was looking at
	Name     string `json:"name"`     // empty means the computer's own name
	Pages    []Page `json:"pages"`
	// WorkWhenLocked is off unless it is chosen, so a locked computer runs nothing.
	WorkWhenLocked bool   `json:"workWhenLocked"`
	Screenshots    string `json:"screenshots"` // folder. Empty means the usual one
	Containers     string `json:"containers"`  // podman, docker or empty
}

// ErrChanged means someone else, such as a phone moving a button, changed the file first.
var ErrChanged = errors.New("The buttons were changed somewhere else. Check them and save again")

// Current returns the config for editing.
func Current(dir string) (Edit, error) {
	changing.Lock()
	defer changing.Unlock()
	c, was, err := read(dir)
	return Edit{Revision: revision(was), Name: c.Name, Pages: c.Pages, WorkWhenLocked: c.WorkWhenLocked,
		Screenshots: c.Screenshots, Containers: c.Containers}, err
}

// Apply saves an edit. The version before it is kept as config.previous.json.
func Apply(dir string, e Edit) error {
	changing.Lock()
	defer changing.Unlock()
	c, was, err := read(dir)
	if err != nil {
		return err
	}
	if revision(was) != e.Revision {
		return ErrChanged
	}
	for _, p := range e.Pages {
		if strings.TrimSpace(p.Name) == "" {
			return errors.New("Every page needs a name")
		}
		for _, b := range p.Buttons {
			if strings.TrimSpace(b.Label) == "" {
				return fmt.Errorf("A button on %s needs a name", p.Name)
			}
		}
	}
	shots := strings.TrimSpace(e.Screenshots)
	if shots != c.Screenshots && shots != "" {
		if full, err := Expand(shots); err != nil || !filepath.IsAbs(full) || !isFolder(full) {
			return errors.New("That folder does not exist")
		}
	}
	c.Name, c.Pages, c.WorkWhenLocked = strings.TrimSpace(e.Name), e.Pages, e.WorkWhenLocked
	c.Screenshots, c.Containers = shots, e.Containers
	if err := c.check(); err != nil {
		return err
	}
	if err := os.WriteFile(filepath.Join(dir, "config.previous.json"), was, 0o600); err != nil {
		return err
	}
	return save(dir, c)
}

func isFolder(path string) bool {
	i, err := os.Stat(path)
	return err == nil && i.IsDir()
}

func revision(file []byte) string {
	sum := sha256.Sum256(file)
	return hex.EncodeToString(sum[:8])
}

// Check says whether an action makes sense, before it is tried.
func (a Action) Check() error {
	if err := a.check(); err != nil {
		return fmt.Errorf("This button %w", err)
	}
	return nil
}
