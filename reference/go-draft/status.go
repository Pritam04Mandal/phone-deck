package main

import (
	"sort"
	"strings"
	"sync"
	"time"
)

type Container struct {
	Name string `json:"name"`
	Up   bool   `json:"up"`
}

// Status uses -1 and nil for things this computer cannot report.
type Status struct {
	CPU        int         `json:"cpu"`
	Mem        int         `json:"mem"`
	Volume     int         `json:"volume"`
	MicMuted   *bool       `json:"micMuted"`
	Title      string      `json:"title"`
	Artist     string      `json:"artist"`
	Playing    bool        `json:"playing"`
	Containers []Container `json:"containers"`
}

// collector gathers numbers in the background, and only while a phone is watching.
type collector struct {
	mu      sync.Mutex
	last    Status
	ready   bool
	asked   time.Time
	running bool
	wake    chan struct{}
}

func (c *collector) get() Status {
	c.mu.Lock()
	c.asked = time.Now()
	if !c.running {
		c.running = true
		c.wake = make(chan struct{}, 1)
		go c.loop()
	}
	s := c.last
	if !c.ready {
		s = Status{CPU: -1, Mem: -1, Volume: -1}
	}
	c.mu.Unlock()
	return s
}

func (c *collector) refreshSoon() {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.wake != nil {
		select {
		case c.wake <- struct{}{}:
		default:
		}
	}
}

func (c *collector) loop() {
	for {
		s := Status{CPU: cpuPercent(), Mem: memPercent(), Volume: getVolume(), MicMuted: micMuted(), Containers: containers()}
		s.Title, s.Artist, s.Playing = nowPlaying()
		c.mu.Lock()
		c.last, c.ready = s, true
		if time.Since(c.asked) > 15*time.Second {
			c.running, c.ready = false, false
			c.mu.Unlock()
			return
		}
		c.mu.Unlock()
		select {
		case <-c.wake:
		case <-time.After(2 * time.Second):
		}
	}
}

// containers returns nil when neither Podman nor Docker answers.
func containers() []Container {
	for _, tool := range []string{"podman", "docker"} {
		if !has(tool) {
			continue
		}
		out, err := output(tool, "ps", "-a", "--format", "{{.Names}}\t{{.State}}")
		if err != nil {
			continue
		}
		list := []Container{}
		for _, l := range strings.Split(out, "\n") {
			if n, st, ok := strings.Cut(strings.TrimSpace(l), "\t"); ok {
				list = append(list, Container{n, strings.HasPrefix(strings.ToLower(st), "running") || strings.HasPrefix(st, "Up")})
			}
		}
		sort.Slice(list, func(i, j int) bool { return list[i].Name < list[j].Name })
		return list
	}
	return nil
}

func percent(part, whole float64) int {
	if whole <= 0 {
		return -1
	}
	return min(100, max(0, int(part/whole*100+.5)))
}
