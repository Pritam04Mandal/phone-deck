// Package phones keeps the list of paired phones. Only a hash of each phone's key is stored.
package phones

import (
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"
)

type Phone struct {
	ID      string    `json:"id"`
	Name    string    `json:"name"`
	Device  string    `json:"device"` // the USB serial it was paired through
	KeyHash string    `json:"keyHash"`
	Paired  time.Time `json:"paired"`
}

type Store struct {
	path string
	mu   sync.Mutex
	list []Phone
}

func Open(dir string) (*Store, error) {
	s := &Store{path: filepath.Join(dir, "phones.json")}
	b, err := os.ReadFile(s.path)
	if errors.Is(err, fs.ErrNotExist) {
		return s, nil
	}
	if err != nil {
		return nil, err
	}
	if err := json.Unmarshal(b, &s.list); err != nil {
		return nil, fmt.Errorf("phones.json: %w", err)
	}
	return s, nil
}

func random(n int) string {
	b := make([]byte, n)
	rand.Read(b) // never fails: Go stops the program if the system has no randomness
	return hex.EncodeToString(b)
}

// The key is 256 random bits, so a plain hash is enough. Slow password hashes are for guessable secrets.
func hash(key string) string {
	sum := sha256.Sum256([]byte(key))
	return hex.EncodeToString(sum[:])
}

// Add stores a new phone and returns its key, which is not kept.
// Pairing the same device again replaces its old entry; replaced lists the ids that stopped working.
func (s *Store) Add(name, device string) (p Phone, key string, replaced []string, err error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	key = random(32)
	p = Phone{ID: random(8), Name: name, Device: device, KeyHash: hash(key), Paired: time.Now().UTC().Truncate(time.Second)}
	var next []Phone
	for _, old := range s.list {
		if device != "" && old.Device == device {
			replaced = append(replaced, old.ID)
		} else {
			next = append(next, old)
		}
	}
	next = append(next, p)
	if err = s.save(next); err != nil {
		return Phone{}, "", nil, err
	}
	return p, key, replaced, nil
}

// Check returns the phone if the key is right.
func (s *Store) Check(id, key string) (Phone, bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	got := []byte(hash(key))
	for _, p := range s.list {
		if p.ID == id {
			return p, subtle.ConstantTimeCompare(got, []byte(p.KeyHash)) == 1
		}
	}
	return Phone{}, false
}

func (s *Store) List() []Phone {
	s.mu.Lock()
	defer s.mu.Unlock()
	return append([]Phone(nil), s.list...)
}

// Remove takes an id or a name. A name shared by several phones is refused.
func (s *Store) Remove(what string) (Phone, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	found := -1
	for i, p := range s.list {
		if p.ID == what {
			found = i
			break
		}
		if strings.EqualFold(p.Name, what) {
			if found >= 0 {
				return Phone{}, fmt.Errorf("more than one phone is called %q, use its id", what)
			}
			found = i
		}
	}
	if found < 0 {
		return Phone{}, fmt.Errorf("no paired phone called %q", what)
	}
	p := s.list[found]
	next := append(append([]Phone(nil), s.list[:found]...), s.list[found+1:]...)
	return p, s.save(next)
}

// save writes to a second file first, so a crash cannot leave half a list.
func (s *Store) save(next []Phone) error {
	if next == nil {
		next = []Phone{}
	}
	b, err := json.MarshalIndent(next, "", "  ")
	if err != nil {
		return err
	}
	tmp := s.path + ".new"
	if err := os.WriteFile(tmp, append(b, '\n'), 0o600); err != nil {
		return err
	}
	if err := os.Rename(tmp, s.path); err != nil {
		return err
	}
	s.list = next
	return nil
}
