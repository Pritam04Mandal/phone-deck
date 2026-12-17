package phones

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestKeysAreHashedAndRemovable(t *testing.T) {
	dir := t.TempDir()
	s, err := Open(dir)
	if err != nil {
		t.Fatal(err)
	}
	a, keyA, _, err := s.Add("Pixel", "serialA")
	if err != nil {
		t.Fatal(err)
	}
	b, keyB, _, err := s.Add("Oppo", "serialB")
	if err != nil {
		t.Fatal(err)
	}
	raw, _ := os.ReadFile(filepath.Join(dir, "phones.json"))
	if strings.Contains(string(raw), keyA) || strings.Contains(string(raw), keyB) {
		t.Fatal("phones.json contains a key")
	}
	if len(keyA) != 64 || keyA == keyB {
		t.Fatal("keys must be long and different")
	}

	s, err = Open(dir) // as after a restart
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := s.Check(a.ID, keyA); !ok {
		t.Error("the right key was refused")
	}
	for _, bad := range [][2]string{{a.ID, keyB}, {a.ID, ""}, {"", keyA}, {b.ID, keyA}, {a.ID, a.KeyHash}} {
		if _, ok := s.Check(bad[0], bad[1]); ok {
			t.Errorf("accepted %v", bad)
		}
	}
	if _, err := s.Remove("pixel"); err != nil {
		t.Fatal(err)
	}
	if _, ok := s.Check(a.ID, keyA); ok {
		t.Error("a removed phone was accepted")
	}
	if _, ok := s.Check(b.ID, keyB); !ok {
		t.Error("removing one phone affected another")
	}
	if _, err := s.Remove("nobody"); err == nil {
		t.Error("removing an unknown phone should fail")
	}
}

func TestPairingAgainReplacesTheOldKey(t *testing.T) {
	s, _ := Open(t.TempDir())
	a, oldKey, _, _ := s.Add("Oppo", "serial")
	_, _, replaced, _ := s.Add("Oppo", "serial")
	if len(replaced) != 1 || replaced[0] != a.ID || len(s.List()) != 1 {
		t.Error("the old entry was not replaced")
	}
	if _, ok := s.Check(a.ID, oldKey); ok {
		t.Error("the old key still works")
	}
}
