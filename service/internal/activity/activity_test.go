package activity

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestKeepsSevenDays(t *testing.T) {
	dir := t.TempDir()
	l := Open(dir)
	if list, err := l.Recent(5); len(list) != 0 || err != nil {
		t.Error("no file yet should mean no entries", list, err)
	}
	now := time.Now()
	for _, e := range []Entry{
		{Time: now.Add(-Keep - time.Minute), Button: "old"},
		{Time: now.Add(-Keep + time.Minute), Button: "nearly"},
		{Time: now, Button: "new", OK: true, MS: 1200, Output: "a\nb"},
	} {
		if err := l.Add(e); err != nil {
			t.Fatal(err)
		}
	}
	f, _ := os.OpenFile(filepath.Join(dir, "activity.jsonl"), os.O_APPEND|os.O_WRONLY, 0)
	f.WriteString(`{"time":"2026-`) // cut short
	f.Close()

	names := func() string {
		list, err := l.Recent(10)
		if err != nil {
			t.Fatal(err)
		}
		var s []string
		for _, e := range list {
			s = append(s, e.Button)
		}
		return strings.Join(s, ",")
	}
	if names() != "nearly,new" {
		t.Error(names())
	}
	if err := l.Prune(); err != nil {
		t.Fatal(err)
	}
	b, _ := os.ReadFile(filepath.Join(dir, "activity.jsonl"))
	if strings.Contains(string(b), "old") || strings.Count(string(b), "\n") != 2 {
		t.Errorf("%s", b)
	}
	l.Add(Entry{Time: now, Button: "after"})
	if names() != "nearly,new,after" {
		t.Error(names())
	}
	if list, _ := l.Recent(1); len(list) != 1 || list[0].Button != "after" {
		t.Error(list)
	}
}
