package platform

import (
	"errors"
	"fmt"
	"syscall"
	"unsafe"
)

var (
	user32        = syscall.NewLazyDLL("user32.dll")
	sendInput     = user32.NewProc("SendInput")
	mapVirtualKey = user32.NewProc("MapVirtualKeyW")
)

var modCodes = map[string]uint16{"ctrl": 0xA2, "alt": 0xA4, "shift": 0xA0, "super": 0x5B}

var mediaCodes = map[string]uint16{
	"playpause": 0xB3, "next": 0xB0, "previous": 0xB1, "volumeup": 0xAF, "volumedown": 0xAE, "mute": 0xAD,
}

var namedCodes = map[string]uint16{
	"enter": 0x0D, "esc": 0x1B, "tab": 0x09, "space": 0x20, "backspace": 0x08, "delete": 0x2E, "insert": 0x2D,
	"up": 0x26, "down": 0x28, "left": 0x25, "right": 0x27, "home": 0x24, "end": 0x23, "pageup": 0x21, "pagedown": 0x22,
	"minus": 0xBD, "equal": 0xBB, "comma": 0xBC, "period": 0xBE, "slash": 0xBF, "backtick": 0xC0, "printscreen": 0x2C,
	"f1": 0x70, "f2": 0x71, "f3": 0x72, "f4": 0x73, "f5": 0x74, "f6": 0x75,
	"f7": 0x76, "f8": 0x77, "f9": 0x78, "f10": 0x79, "f11": 0x7A, "f12": 0x7B,
}

// keyCode returns the Windows virtual key. Letters and digits use their own capital character.
func keyCode(name string) (uint16, bool) {
	if len(name) == 1 {
		switch c := name[0]; {
		case c >= 'a' && c <= 'z':
			return uint16(c - 'a' + 'A'), true
		case c >= '0' && c <= '9':
			return uint16(c), true
		}
	}
	c, ok := namedCodes[name]
	return c, ok
}

// extended lists the keys Windows expects to be marked as such.
func extended(vk uint16) bool {
	return vk >= 0x21 && vk <= 0x28 || vk >= 0x2C && vk <= 0x2E || vk == 0x5B || vk >= 0xAD && vk <= 0xB3
}

// keyInput matches the 64-bit INPUT structure for a keyboard event.
type keyInput struct {
	kind  uint32
	_     uint32
	vk    uint16
	scan  uint16
	flags uint32
	time  uint32
	_     uint32
	extra uintptr
	_     [8]byte
}

func event(vk uint16, up bool) keyInput {
	const keyboard, flagExtended, flagUp = 1, 1, 2
	scan, _, _ := mapVirtualKey.Call(uintptr(vk), 0)
	k := keyInput{kind: keyboard, vk: vk, scan: uint16(scan)}
	if extended(vk) {
		k.flags |= flagExtended
	}
	if up {
		k.flags |= flagUp
	}
	return k
}

// chord lists the events for holding mods, tapping key and letting go in reverse order.
func chord(mods []uint16, key uint16) []keyInput {
	var in []keyInput
	for _, m := range mods {
		in = append(in, event(m, false))
	}
	in = append(in, event(key, false), event(key, true))
	for i := len(mods) - 1; i >= 0; i-- {
		in = append(in, event(mods[i], true))
	}
	return in
}

func send(in []keyInput) error {
	n, _, _ := sendInput.Call(uintptr(len(in)), uintptr(unsafe.Pointer(&in[0])), unsafe.Sizeof(in[0]))
	if int(n) == len(in) {
		return nil
	}
	// Let go of everything, so a half-sent hotkey cannot leave Ctrl or Windows held down.
	for _, k := range in {
		up := event(k.vk, true)
		sendInput.Call(1, uintptr(unsafe.Pointer(&up)), unsafe.Sizeof(up))
	}
	return errors.New("Windows blocked the key press")
}

// comeForward lets the next app this program starts open in front of other windows.
// Windows only allows that for the program behind the latest input. The press came from the phone, which
// Windows cannot know, so this taps a key code that means nothing to any app.
func comeForward() {
	const unassigned = 0xE8
	send(chord(nil, unassigned))
}

// SendKeys presses a hotkey in whichever window is in front.
// Windows silently ignores it when that window runs as administrator.
func SendKeys(mods []string, key string) error {
	vk, ok := keyCode(key)
	if !ok {
		return fmt.Errorf("unknown key %q", key)
	}
	var m []uint16
	for _, name := range mods {
		m = append(m, modCodes[name])
	}
	return send(chord(m, vk))
}

func Media(name string) error {
	vk, ok := mediaCodes[name]
	if !ok {
		return fmt.Errorf("unknown media key %q", name)
	}
	return send(chord(nil, vk))
}
