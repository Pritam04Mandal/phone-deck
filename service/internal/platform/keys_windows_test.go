package platform

import (
	"testing"
	"unsafe"
)

func TestEveryKeyHasACode(t *testing.T) {
	for k := range Keys {
		if c, ok := keyCode(k); !ok || c == 0 {
			t.Errorf("no code for key %q", k)
		}
	}
	for m := range Mods {
		if modCodes[m] == 0 {
			t.Errorf("no code for modifier %q", m)
		}
	}
	for m := range MediaKeys {
		if m == "micmute" {
			continue // not a key, see runner
		}
		if mediaCodes[m] == 0 {
			t.Errorf("no code for media key %q", m)
		}
	}
}

func TestStructuresMatchWindows(t *testing.T) {
	if s := unsafe.Sizeof(keyInput{}); s != 40 {
		t.Errorf("INPUT is %d bytes, Windows expects 40", s)
	}
	if s := unsafe.Sizeof(shellExecuteInfo{}); s != 112 {
		t.Errorf("SHELLEXECUTEINFOW is %d bytes, Windows expects 112", s)
	}
}

func TestChordReleasesInReverse(t *testing.T) {
	in := chord([]uint16{0xA2, 0xA0}, 'S')
	want := []struct {
		vk uint16
		up bool
	}{{0xA2, false}, {0xA0, false}, {'S', false}, {'S', true}, {0xA0, true}, {0xA2, true}}
	if len(in) != len(want) {
		t.Fatal(len(in))
	}
	for i, w := range want {
		if in[i].vk != w.vk || (in[i].flags&2 != 0) != w.up {
			t.Errorf("event %d: %+v", i, in[i])
		}
	}
}

func TestDecode(t *testing.T) {
	if s := Decode([]byte("héllo")); s != "héllo" {
		t.Error(s)
	}
	if s := Decode([]byte{'a', 0x82, 'b'}); len([]rune(s)) != 3 || s[0] != 'a' {
		t.Errorf("%q", s)
	}
}
