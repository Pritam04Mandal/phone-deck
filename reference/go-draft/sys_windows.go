package main

import (
	"errors"
	"fmt"
	"os/exec"
	"strings"
	"syscall"
	"time"
	"unsafe"
)

var (
	user32       = syscall.NewLazyDLL("user32.dll")
	kernel32     = syscall.NewLazyDLL("kernel32.dll")
	shell32      = syscall.NewLazyDLL("shell32.dll")
	sendInput    = user32.NewProc("SendInput")
	shellExecute = shell32.NewProc("ShellExecuteW")
	systemTimes  = kernel32.NewProc("GetSystemTimes")
	memoryStatus = kernel32.NewProc("GlobalMemoryStatusEx")
	setOutputCP  = kernel32.NewProc("SetConsoleOutputCP")
	getMode      = kernel32.NewProc("GetConsoleMode")
	setMode      = kernel32.NewProc("SetConsoleMode")
)

// prepareConsole turns on UTF-8 and colours so the QR code draws properly.
func prepareConsole() {
	setOutputCP.Call(65001)
	var mode uint32
	if ok, _, _ := getMode.Call(uintptr(syscall.Stdout), uintptr(unsafe.Pointer(&mode))); ok != 0 {
		setMode.Call(uintptr(syscall.Stdout), uintptr(mode|4))
	}
}

func hideWindow(c *exec.Cmd) { c.SysProcAttr = &syscall.SysProcAttr{HideWindow: true} }

func shellOpen(what string) error {
	verb, _ := syscall.UTF16PtrFromString("open")
	file, err := syscall.UTF16PtrFromString(what)
	if err != nil {
		return err
	}
	// ShellExecute reports success with any value above 32.
	if r, _, _ := shellExecute.Call(0, uintptr(unsafe.Pointer(verb)), uintptr(unsafe.Pointer(file)), 0, 0, 1); r <= 32 {
		return fmt.Errorf("Windows could not open %s", what)
	}
	return nil
}

func openURL(u string) error { return shellOpen(u) }

func openApp(names []string) error {
	for _, n := range names {
		if p, err := exec.LookPath(n); err == nil && shellOpen(p) == nil {
			return nil
		}
		if shellOpen(n) == nil {
			return nil
		}
	}
	return fmt.Errorf("Not installed: %s", strings.Join(names, ", "))
}

// keyInput matches the 64-bit INPUT structure.
type keyInput struct {
	Type  uint32
	_     uint32
	Vk    uint16
	Scan  uint16
	Flags uint32
	Time  uint32
	_     uint32
	Extra uintptr
	_     [8]byte
}

func extended(vk int) bool {
	return vk >= 0x21 && vk <= 0x28 || vk == 0x2C || vk == 0x2E || vk == 0x5B || vk >= 0xAD && vk <= 0xB3
}

func sendKeys(c chord) error {
	ev := func(vk int, up bool) keyInput {
		k := keyInput{Type: 1, Vk: uint16(vk)}
		if extended(vk) {
			k.Flags |= 1
		}
		if up {
			k.Flags |= 2
		}
		return k
	}
	var in []keyInput
	for _, m := range c.mods {
		in = append(in, ev(modCodes[m].win, false))
	}
	in = append(in, ev(c.key.win, false), ev(c.key.win, true))
	for i := len(c.mods) - 1; i >= 0; i-- {
		in = append(in, ev(modCodes[c.mods[i]].win, true))
	}
	n, _, _ := sendInput.Call(uintptr(len(in)), uintptr(unsafe.Pointer(&in[0])), unsafe.Sizeof(in[0]))
	if int(n) != len(in) {
		return errors.New("Windows blocked the key press. The app in front may be running as administrator")
	}
	return nil
}

func mediaKey(what string) error {
	c, err := parseHotkey(what)
	if err != nil {
		return err
	}
	return sendKeys(c)
}

// Windows has no simple way to read these, so the phone shows volume buttons instead of a slider.
func nowPlaying() (string, string, bool) { return "", "", false }
func getVolume() int                     { return -1 }
func setVolume(int) error                { return errors.New("Use the volume buttons on Windows") }
func micMuted() *bool                    { return nil }
func toggleMic() error                   { return errors.New("Mic control is not available on Windows yet") }

var lastIdle, lastTotal uint64

func cpuPercent() int {
	sample := func() (idle, total uint64) {
		var i, k, u syscall.Filetime
		systemTimes.Call(uintptr(unsafe.Pointer(&i)), uintptr(unsafe.Pointer(&k)), uintptr(unsafe.Pointer(&u)))
		v := func(f syscall.Filetime) uint64 { return uint64(f.HighDateTime)<<32 | uint64(f.LowDateTime) }
		return v(i), v(k) + v(u) // kernel time already includes idle time
	}
	if lastTotal == 0 {
		lastIdle, lastTotal = sample()
		time.Sleep(250 * time.Millisecond)
	}
	idle, total := sample()
	d := float64(total - lastTotal)
	p := percent(d-float64(idle-lastIdle), d)
	lastIdle, lastTotal = idle, total
	return p
}

func memPercent() int {
	var m struct {
		Length, Load uint32
		_            [7]uint64
	}
	m.Length = uint32(unsafe.Sizeof(m))
	if ok, _, _ := memoryStatus.Call(uintptr(unsafe.Pointer(&m))); ok == 0 {
		return -1
	}
	return int(m.Load)
}
