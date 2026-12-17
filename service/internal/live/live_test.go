package live

import (
	"context"
	"testing"
	"time"
)

func TestParseContainers(t *testing.T) {
	c := parseContainers("web\trunning\r\nold\texited\napi,alias\tRunning\ndb\tcreated\n\nnonsense\n")
	if c.Running != 2 || c.Total != 4 || c.List[0].Name != "api" || c.List[1].Name != "web" || c.List[2].Name != "db" {
		t.Errorf("%+v", c)
	}
	if c := parseContainers(""); c == nil || c.Total != 0 || c.List == nil {
		t.Error("an engine without containers is still available")
	}
}

func TestNoEngineIsNotAnError(t *testing.T) {
	defer func(was []string) { engines = was }(engines)
	engines = []string{"no-such-engine", "go"} // "go" exists but does not understand the question
	if c := readContainers(context.Background()); c != nil {
		t.Error(c)
	}
}

func TestOnlyRunsWhileWatched(t *testing.T) {
	var b Board
	b.Refresh() // nobody watches, so this does nothing
	one, stopOne := b.Watch()
	two, stopTwo := b.Watch()
	for _, ch := range []<-chan Status{one, two} {
		select {
		case <-ch:
		case <-time.After(5 * time.Second):
			t.Fatal("no status")
		}
	}
	stopOne()
	stopOne()
	if b.stop == nil {
		t.Error("stopped while a phone still watches")
	}
	// After Refresh there is news even when nothing changed.
	for len(two) > 0 {
		<-two
	}
	b.Refresh()
	select {
	case <-two:
	case <-time.After(5 * time.Second):
		t.Error("no news after Refresh")
	}
	stopTwo()
	if b.stop != nil {
		t.Error("still reading with nobody watching")
	}
}
