package platform

import "testing"

// These read the real computer. They change nothing, and skip what it does not have.
func TestSensors(t *testing.T) {
	if busy, total, err := CPUTimes(); err != nil || total == 0 || busy > total {
		t.Error(busy, total, err)
	}
	if m, err := Memory(); err != nil || m < 1 || m > 100 {
		t.Error(m, err)
	}
	if level, muted, err := Volume(); err != nil {
		t.Log("volume:", err)
	} else if level < 0 || level > 100 {
		t.Error(level)
	} else {
		t.Log("volume", level, "muted", muted)
	}
	if muted, err := Mic(); err != nil {
		t.Log("mic:", err)
	} else {
		t.Log("mic muted", muted)
	}
	for range 50 { // often, because a mistake with memory would show up as a crash
		if _, err := NowPlaying(); err != nil {
			t.Skip("song:", err)
		}
		Volume()
	}
	s, _ := NowPlaying()
	t.Log("song found", s.Title != "", "artist found", s.Artist != "", "playing", s.Playing)
}
