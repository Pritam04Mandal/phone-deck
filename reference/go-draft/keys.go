package main

import (
	"fmt"
	"runtime"
	"strings"
)

// code holds one key's number on each system: Linux input code, Windows virtual key, macOS key code.
type code struct{ linux, win, mac int }

type chord struct {
	mods []string // ctrl, alt, shift, super
	key  code
	name string
}

var modCodes = map[string]code{"ctrl": {29, 0xA2, 59}, "alt": {56, 0xA4, 58}, "shift": {42, 0xA0, 56}, "super": {125, 0x5B, 55}}

var keyCodes = map[string]code{
	"a": {30, 'A', 0}, "b": {48, 'B', 11}, "c": {46, 'C', 8}, "d": {32, 'D', 2}, "e": {18, 'E', 14}, "f": {33, 'F', 3},
	"g": {34, 'G', 5}, "h": {35, 'H', 4}, "i": {23, 'I', 34}, "j": {36, 'J', 38}, "k": {37, 'K', 40}, "l": {38, 'L', 37},
	"m": {50, 'M', 46}, "n": {49, 'N', 45}, "o": {24, 'O', 31}, "p": {25, 'P', 35}, "q": {16, 'Q', 12}, "r": {19, 'R', 15},
	"s": {31, 'S', 1}, "t": {20, 'T', 17}, "u": {22, 'U', 32}, "v": {47, 'V', 9}, "w": {17, 'W', 13}, "x": {45, 'X', 7},
	"y": {21, 'Y', 16}, "z": {44, 'Z', 6},
	"1": {2, '1', 18}, "2": {3, '2', 19}, "3": {4, '3', 20}, "4": {5, '4', 21}, "5": {6, '5', 23},
	"6": {7, '6', 22}, "7": {8, '7', 26}, "8": {9, '8', 28}, "9": {10, '9', 25}, "0": {11, '0', 29},
	"f1": {59, 0x70, 122}, "f2": {60, 0x71, 120}, "f3": {61, 0x72, 99}, "f4": {62, 0x73, 118}, "f5": {63, 0x74, 96}, "f6": {64, 0x75, 97},
	"f7": {65, 0x76, 98}, "f8": {66, 0x77, 100}, "f9": {67, 0x78, 101}, "f10": {68, 0x79, 109}, "f11": {87, 0x7A, 103}, "f12": {88, 0x7B, 111},
	"enter": {28, 0x0D, 36}, "esc": {1, 0x1B, 53}, "tab": {15, 0x09, 48}, "space": {57, 0x20, 49}, "backspace": {14, 0x08, 51}, "delete": {111, 0x2E, 117},
	"up": {103, 0x26, 126}, "down": {108, 0x28, 125}, "left": {105, 0x25, 123}, "right": {106, 0x27, 124},
	"home": {102, 0x24, 115}, "end": {107, 0x23, 119}, "pageup": {104, 0x21, 116}, "pagedown": {109, 0x22, 121},
	"minus": {12, 0xBD, 27}, "equal": {13, 0xBB, 24}, "comma": {51, 0xBC, 43}, "period": {52, 0xBE, 47}, "slash": {53, 0xBF, 44}, "backtick": {41, 0xC0, 50},
	"printscreen": {99, 0x2C, -1},
	// No AppleScript equivalent: on a Mac these go to Spotify or Music instead.
	"playpause": {164, 0xB3, -1}, "next": {163, 0xB0, -1}, "previous": {165, 0xB1, -1},
	"volumeup": {115, 0xAF, -1}, "volumedown": {114, 0xAE, -1}, "volumemute": {113, 0xAD, -1},
}

func parseHotkey(s string) (chord, error) {
	var c chord
	parts := strings.Split(strings.ToLower(strings.ReplaceAll(s, " ", "")), "+")
	for i, p := range parts {
		if i == len(parts)-1 {
			k, ok := keyCodes[p]
			if !ok {
				return c, fmt.Errorf("unknown key %q in hotkey %q", p, s)
			}
			if runtime.GOOS == "darwin" && k.mac < 0 {
				return c, fmt.Errorf("key %q does not exist on a Mac", p)
			}
			c.key, c.name = k, p
			break
		}
		switch p {
		case "mod":
			p = "ctrl"
			if runtime.GOOS == "darwin" {
				p = "super"
			}
		case "cmd", "win", "meta", "super":
			p = "super"
		case "option":
			p = "alt"
		case "control":
			p = "ctrl"
		}
		if _, ok := modCodes[p]; !ok {
			return c, fmt.Errorf("unknown modifier %q in hotkey %q", p, s)
		}
		c.mods = append(c.mods, p)
	}
	return c, nil
}
