package pairing

import (
	"testing"
	"time"
)

func TestCodes(t *testing.T) {
	c := New()
	now := time.Now()
	c.now = func() time.Time { return now }

	code, _ := c.Create("a", "A")
	if _, ok := c.Use("wrong"); ok {
		t.Error("accepted a wrong code")
	}
	if _, ok := c.Use(code); !ok {
		t.Error("refused a good code")
	}
	if _, ok := c.Use(code); ok {
		t.Error("a code worked twice")
	}

	code, _ = c.Create("a", "A")
	now = now.Add(Lifetime)
	if _, ok := c.Use(code); ok {
		t.Error("an expired code worked")
	}

	first, _ := c.Create("a", "A")
	other, _ := c.Create("b", "B")
	c.Create("a", "A")
	if _, ok := c.Use(first); ok {
		t.Error("a newer code should cancel the older one")
	}
	if _, ok := c.Use(other); !ok {
		t.Error("another phone's code was cancelled")
	}
}
