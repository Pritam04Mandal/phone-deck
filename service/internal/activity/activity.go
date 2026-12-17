// Package activity keeps a record of every press in activity.jsonl, one line each, for seven days.
package activity

import (
	"bufio"
	"bytes"
	"encoding/json"
	"errors"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"sync"
	"time"
)

// Keep is how long an entry stays.
const Keep = 7 * 24 * time.Hour

// Entry is one press. The command itself is left out, as it is everywhere outside config.json.
type Entry struct {
	Time    time.Time `json:"time"`
	Phone   string    `json:"phone"`
	PhoneID string    `json:"phone_id"`
	Button  string    `json:"button"`       // its label
	ID      string    `json:"id,omitempty"` // empty for the mic and music tiles
	OK      bool      `json:"ok"`
	MS      int64     `json:"ms"`
	Line    string    `json:"line"`
	Output  string    `json:"output,omitempty"`
}

type Log struct {
	path string
	mu   sync.Mutex
}

func Open(dir string) *Log { return &Log{path: filepath.Join(dir, "activity.jsonl")} }

func (l *Log) Add(e Entry) error {
	b, err := json.Marshal(e)
	if err != nil {
		return err
	}
	l.mu.Lock()
	defer l.mu.Unlock()
	f, err := os.OpenFile(l.path, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o600)
	if err != nil {
		return err
	}
	_, err = f.Write(append(b, '\n'))
	return errors.Join(err, f.Close())
}

// Recent returns the last n entries, oldest first.
func (l *Log) Recent(n int) ([]Entry, error) {
	var list []Entry
	old := time.Now().Add(-Keep)
	err := l.each(func(e Entry, _ []byte) {
		if e.Time.After(old) {
			list = append(list, e)
		}
	})
	return list[max(0, len(list)-n):], err
}

// Clear forgets every entry.
func (l *Log) Clear() error {
	l.mu.Lock()
	defer l.mu.Unlock()
	err := os.Remove(l.path)
	if errors.Is(err, fs.ErrNotExist) {
		return nil
	}
	return err
}

// Prune removes entries older than Keep.
func (l *Log) Prune() error {
	l.mu.Lock()
	defer l.mu.Unlock()
	old := time.Now().Add(-Keep)
	var kept bytes.Buffer
	dropped := false
	err := l.each(func(e Entry, line []byte) {
		if e.Time.After(old) {
			kept.Write(line)
		} else {
			dropped = true
		}
	})
	if err != nil || !dropped {
		return err
	}
	tmp := l.path + ".new"
	if err := os.WriteFile(tmp, kept.Bytes(), 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, l.path)
}

// each reads the file line by line. A line cut short, for example by a power cut, counts as very old.
func (l *Log) each(f func(Entry, []byte)) error {
	file, err := os.Open(l.path)
	if errors.Is(err, fs.ErrNotExist) {
		return nil
	}
	if err != nil {
		return err
	}
	defer file.Close()
	r := bufio.NewReader(file)
	for {
		line, err := r.ReadBytes('\n')
		if len(bytes.TrimSpace(line)) > 0 {
			var e Entry
			if json.Unmarshal(line, &e) != nil {
				e = Entry{}
			}
			f(e, line)
		}
		if errors.Is(err, io.EOF) {
			return nil
		}
		if err != nil {
			return err
		}
	}
}
