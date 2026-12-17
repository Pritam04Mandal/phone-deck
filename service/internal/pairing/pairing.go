// Package pairing hands out one-time codes. They live in memory only.
package pairing

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"sync"
	"time"
)

const Lifetime = 3 * time.Minute

// Ticket is one pairing attempt for one phone.
type Ticket struct {
	Device  string
	Name    string
	expires time.Time
	Done    chan struct{} // closed when the code has been used
}

type Codes struct {
	mu   sync.Mutex
	open map[[32]byte]*Ticket
	now  func() time.Time
}

func New() *Codes { return &Codes{open: map[[32]byte]*Ticket{}, now: time.Now} }

// Create makes a code for a device and cancels any earlier one for it.
func (c *Codes) Create(device, name string) (string, *Ticket) {
	b := make([]byte, 16)
	rand.Read(b)
	code := hex.EncodeToString(b)
	c.mu.Lock()
	defer c.mu.Unlock()
	for k, t := range c.open {
		if t.Device == device || !c.now().Before(t.expires) {
			delete(c.open, k)
		}
	}
	t := &Ticket{Device: device, Name: name, expires: c.now().Add(Lifetime), Done: make(chan struct{})}
	c.open[sha256.Sum256([]byte(code))] = t
	return code, t
}

// Use spends a code. It works once, and only before it expires.
func (c *Codes) Use(code string) (*Ticket, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	k := sha256.Sum256([]byte(code))
	t := c.open[k]
	if t == nil {
		return nil, false
	}
	delete(c.open, k)
	return t, c.now().Before(t.expires)
}
