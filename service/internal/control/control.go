// Package control lets this computer's own commands talk to the running service.
// It is a Unix socket in the config folder, which phones cannot reach. Windows 10 and later support these too.
package control

import (
	"encoding/json"
	"errors"
	"io"
	"net"
	"os"
	"path/filepath"
	"time"
)

// ErrNotRunning means no service is using this config folder.
var ErrNotRunning = errors.New("Phone Deck is not running")

type Request struct {
	Cmd  string          `json:"cmd"`
	Arg  string          `json:"arg,omitempty"`
	Body json.RawMessage `json:"body,omitempty"` // what the desktop window sends with some commands
}

const maxRequest = 4 << 20

// Reply is sent one or more times. The last one has Done set.
type Reply struct {
	Text  string `json:"text,omitempty"`
	Data  any    `json:"data,omitempty"` // for the desktop window
	Error string `json:"error,omitempty"`
	Done  bool   `json:"done,omitempty"`
}

func path(dir string) string { return filepath.Join(dir, "control.sock") }

// Listen fails if another service already uses this folder.
func Listen(dir string) (net.Listener, error) {
	if c, err := net.DialTimeout("unix", path(dir), time.Second); err == nil {
		c.Close()
		return nil, errors.New("Phone Deck is already running")
	}
	os.Remove(path(dir)) // left behind by a crash
	ln, err := net.Listen("unix", path(dir))
	if err != nil {
		return nil, err
	}
	return ln, os.Chmod(path(dir), 0o600)
}

// Serve passes each request to handle, which may answer several times.
func Serve(ln net.Listener, handle func(Request, func(Reply)) error) {
	for {
		c, err := ln.Accept()
		if err != nil {
			return
		}
		go func() {
			defer c.Close()
			c.SetReadDeadline(time.Now().Add(5 * time.Second))
			var r Request
			if json.NewDecoder(io.LimitReader(c, maxRequest)).Decode(&r) != nil {
				return
			}
			enc := json.NewEncoder(c)
			last := Reply{Done: true}
			if err := handle(r, func(a Reply) { enc.Encode(a) }); err != nil {
				last.Error = err.Error()
			}
			enc.Encode(last)
		}()
	}
}

// Call sends one request and passes each line of the answer to show.
func Call(dir string, r Request, show func(string)) error {
	c, err := net.DialTimeout("unix", path(dir), time.Second)
	if err != nil {
		return ErrNotRunning
	}
	defer c.Close()
	if err := json.NewEncoder(c).Encode(r); err != nil {
		return err
	}
	dec := json.NewDecoder(c)
	for {
		var a Reply
		if err := dec.Decode(&a); err != nil {
			return errors.New("Phone Deck stopped before it answered")
		}
		if a.Text != "" {
			show(a.Text)
		}
		if a.Error != "" {
			return errors.New(a.Error)
		}
		if a.Done {
			return nil
		}
	}
}
