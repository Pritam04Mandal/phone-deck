// Package live reads what the live tiles show, but only while a phone is looking.
package live

import (
	"context"
	"reflect"
	"sync"
	"time"

	"phonedeck/service/internal/platform"
)

// Status is everything the tiles show. A missing part is not available on this computer right now.
type Status struct {
	CPU        *int           `json:"cpu,omitempty"`    // percent
	Memory     *int           `json:"memory,omitempty"` // percent
	Volume     *Volume        `json:"volume,omitempty"`
	Mic        *Mic           `json:"mic,omitempty"`
	Song       *platform.Song `json:"song,omitempty"`
	Containers *Containers    `json:"containers,omitempty"`
}

type Volume struct {
	Level int  `json:"level"` // 0 to 100
	Muted bool `json:"muted"`
}

type Mic struct {
	Muted bool `json:"muted"`
}

const (
	every      = time.Second
	cpuEvery   = 2 // readings. A shorter time makes the number jump around
	boxesEvery = 5 * time.Second
	boxesRetry = 30 * time.Second // while there is no engine
)

// Board keeps the latest status and hands it to every phone that watches.
type Board struct {
	Engines func() []string // which container programs to ask. Read again each time

	mu       sync.Mutex
	now      Status
	watchers map[chan Status]bool
	stop     context.CancelFunc
	nudge    chan struct{}
}

// Watch starts sending the status. Only the newest one waits in the channel. Call stop when done.
func (b *Board) Watch() (<-chan Status, func()) {
	ch := make(chan Status, 1)
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.watchers == nil {
		b.watchers = map[chan Status]bool{}
	}
	b.watchers[ch] = true
	if b.stop == nil {
		ctx, cancel := context.WithCancel(context.Background())
		b.stop, b.nudge, b.now = cancel, make(chan struct{}, 1), Status{}
		go b.readQuick(ctx, b.nudge)
		go b.readBoxes(ctx)
	} else {
		ch <- b.now
	}
	var once sync.Once
	return ch, func() {
		once.Do(func() {
			b.mu.Lock()
			defer b.mu.Unlock()
			delete(b.watchers, ch)
			if len(b.watchers) == 0 {
				b.stop()
				b.stop = nil
			}
		})
	}
}

// change updates the status and tells the watchers if anything is different, or always when asked to.
func (b *Board) change(ctx context.Context, always bool, f func(*Status)) {
	b.mu.Lock()
	defer b.mu.Unlock()
	if ctx.Err() != nil {
		return
	}
	next := b.now
	f(&next)
	if !always && reflect.DeepEqual(next, b.now) {
		return
	}
	b.now = next
	for ch := range b.watchers {
		select {
		case <-ch: // nobody needs the older one any more
		default:
		}
		ch <- next
	}
}

func (b *Board) readQuick(ctx context.Context, nudge <-chan struct{}) {
	busy, total, _ := platform.CPUTimes()
	tick := time.NewTicker(every)
	defer tick.Stop()
	asked := false
	for n := 0; ; n++ {
		var cpu *int
		if !asked && (n == 1 || n > 1 && n%cpuEvery == 0) {
			if b2, t2, err := platform.CPUTimes(); err == nil && t2 > total {
				cpu = ptr(percent(b2-busy, t2-total))
				busy, total = b2, t2
			}
		}
		var s Status
		if v, err := platform.Memory(); err == nil {
			s.Memory = &v
		}
		if level, muted, err := platform.Volume(); err == nil {
			s.Volume = &Volume{level, muted}
		}
		if muted, err := platform.Mic(); err == nil {
			s.Mic = &Mic{muted}
		}
		if song, err := platform.NowPlaying(); err == nil {
			s.Song = &song
		}
		b.change(ctx, asked, func(now *Status) {
			s.CPU, s.Containers = now.CPU, now.Containers
			if cpu != nil {
				s.CPU = cpu
			}
			*now = s
		})
		select {
		case <-ctx.Done():
			return
		case <-tick.C:
			asked = false
		case <-nudge:
			asked = true
			n-- // an extra reading, outside the usual rhythm
		}
	}
}

func (b *Board) readBoxes(ctx context.Context) {
	for {
		var engines []string
		if b.Engines != nil {
			engines = b.Engines()
		}
		c := readContainers(ctx, engines)
		b.change(ctx, false, func(now *Status) { now.Containers = c })
		wait := boxesEvery
		if c == nil {
			wait = boxesRetry
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(wait):
		}
	}
}

// Refresh reads again at once, so a change made from the phone shows straight away.
func (b *Board) Refresh() {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.stop == nil {
		return
	}
	select {
	case b.nudge <- struct{}{}:
	default:
	}
}

func percent(part, whole uint64) int { return int((part*100 + whole/2) / whole) }

func ptr(n int) *int { return &n }
