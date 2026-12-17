package runner

import (
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestScreenshotsNeverReplaceAFile(t *testing.T) {
	dir := filepath.Join(t.TempDir(), "new folder")
	now := time.Date(2026, 12, 17, 23, 42, 1, 0, time.Local)
	first, err := keep(dir, now, []byte("1"))
	if err != nil || filepath.Base(first) != "Screenshot 2026-12-17 234201.png" {
		t.Fatal(first, err)
	}
	second, err := keep(dir, now, []byte("2"))
	if err != nil || second == first {
		t.Fatal(second, err)
	}
	if b, _ := os.ReadFile(first); string(b) != "1" {
		t.Error("replaced")
	}
}
