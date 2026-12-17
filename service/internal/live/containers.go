package live

import (
	"context"
	"os/exec"
	"slices"
	"strings"
	"time"

	"phonedeck/service/internal/platform"
)

// Containers lists what Podman or Docker has. It never starts an engine or a virtual machine.
type Containers struct {
	Running int         `json:"running"`
	Total   int         `json:"total"`
	List    []Container `json:"list"` // the first few, running ones first
}

type Container struct {
	Name string `json:"name"`
	Up   bool   `json:"up"`
}

const listed = 8 // the phone shows four, or a few more when there is room

// engines are tried in this order. On some systems "docker" is another name for Podman, so one answer is enough.
var engines = []string{"podman", "docker"}

func readContainers(ctx context.Context) *Containers {
	for _, engine := range engines {
		if c := ask(ctx, engine); c != nil {
			return c
		}
	}
	return nil // neither is installed, or their engine is stopped
}

func ask(ctx context.Context, engine string) *Containers {
	if _, err := exec.LookPath(engine); err != nil {
		return nil
	}
	ctx, cancel := context.WithTimeout(ctx, 8*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, engine, "ps", "--all", "--format", "{{.Names}}\t{{.State}}")
	cmd.WaitDelay = time.Second
	platform.Background(cmd)
	out, err := cmd.Output()
	if err != nil {
		return nil
	}
	return parseContainers(string(out))
}

func parseContainers(out string) *Containers {
	c := &Containers{List: []Container{}}
	for line := range strings.Lines(out) {
		name, state, ok := strings.Cut(strings.TrimSpace(line), "\t")
		if !ok {
			continue
		}
		name, _, _ = strings.Cut(name, ",") // a container can have several names
		up := strings.EqualFold(strings.TrimSpace(state), "running")
		if up {
			c.Running++
		}
		c.List = append(c.List, Container{name, up})
	}
	c.Total = len(c.List)
	slices.SortFunc(c.List, func(a, b Container) int {
		if a.Up != b.Up {
			if a.Up {
				return -1
			}
			return 1
		}
		return strings.Compare(a.Name, b.Name)
	})
	c.List = c.List[:min(len(c.List), listed)]
	return c
}
