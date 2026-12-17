package main

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
	"unsafe"
)

func prepareConsole()        {}
func hideWindow(_ *exec.Cmd) {}
func openURL(u string) error { return start("xdg-open", u) }

func start(name string, args ...string) error {
	cmd := exec.Command(name, args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{Setsid: true} // keep the app open if Phone Deck stops
	if err := cmd.Start(); err != nil {
		return err
	}
	go cmd.Wait()
	return nil
}

func openApp(names []string) error {
	if os.Getenv("DISPLAY") == "" && os.Getenv("WAYLAND_DISPLAY") == "" {
		return errors.New("No desktop found. Start Phone Deck from your desktop, not over SSH")
	}
	for _, n := range names {
		if has(n) {
			return start(n)
		}
	}
	return fmt.Errorf("Not installed: %s", strings.Join(names, ", "))
}

// Key presses go through uinput, a virtual keyboard in the kernel, so they work on X11 and Wayland.
const (
	uiSetEvBit  = 0x40045564
	uiSetKeyBit = 0x40045565
	uiDevCreate = 0x5501
)

type inputEvent struct {
	Time       syscall.Timeval
	Type, Code uint16
	Value      int32
}

type uinputUserDev struct {
	Name                           [80]byte
	Bus, Vendor, Product, Version  uint16
	FFMax                          uint32
	AbsMax, AbsMin, AbsFuzz, AbsFl [64]int32
}

var kbd struct {
	sync.Mutex
	f *os.File
}

func keyboard() (*os.File, error) {
	if kbd.f != nil {
		return kbd.f, nil
	}
	f, err := os.OpenFile("/dev/uinput", os.O_WRONLY, 0)
	if err != nil {
		return nil, errors.New("Hotkeys need a one-time setup, see Linux in the README")
	}
	ioctl := func(req, arg uintptr) error {
		if _, _, e := syscall.Syscall(syscall.SYS_IOCTL, f.Fd(), req, arg); e != 0 {
			return e
		}
		return nil
	}
	err = ioctl(uiSetEvBit, 1)
	for _, set := range []map[string]code{keyCodes, modCodes} {
		for _, c := range set {
			if err == nil {
				err = ioctl(uiSetKeyBit, uintptr(c.linux))
			}
		}
	}
	dev := uinputUserDev{Bus: 3, Vendor: 0x1209, Product: 0x7878, Version: 1}
	copy(dev.Name[:], "Phone Deck")
	if err == nil {
		_, err = f.Write(unsafe.Slice((*byte)(unsafe.Pointer(&dev)), unsafe.Sizeof(dev)))
	}
	if err == nil {
		err = ioctl(uiDevCreate, 0)
	}
	if err != nil {
		f.Close()
		return nil, fmt.Errorf("virtual keyboard: %w", err)
	}
	time.Sleep(400 * time.Millisecond) // the desktop needs a moment to notice a new keyboard
	kbd.f = f
	return f, nil
}

func sendKeys(c chord) error {
	kbd.Lock()
	defer kbd.Unlock()
	f, err := keyboard()
	if err != nil {
		return err
	}
	emit := func(code int, v int32) {
		for _, e := range []inputEvent{{Type: 1, Code: uint16(code), Value: v}, {}} {
			if _, werr := f.Write(unsafe.Slice((*byte)(unsafe.Pointer(&e)), unsafe.Sizeof(e))); werr != nil && err == nil {
				err = werr
			}
		}
		time.Sleep(8 * time.Millisecond)
	}
	for _, m := range c.mods {
		emit(modCodes[m].linux, 1)
	}
	emit(c.key.linux, 1)
	emit(c.key.linux, 0)
	for i := len(c.mods) - 1; i >= 0; i-- {
		emit(modCodes[c.mods[i]].linux, 0)
	}
	return err
}

func mediaKey(what string) error {
	if has("playerctl") {
		arg := map[string]string{"playpause": "play-pause"}[what]
		if arg == "" {
			arg = what
		}
		_, err := output("playerctl", arg)
		return err
	}
	c, err := parseHotkey(what)
	if err != nil {
		return err
	}
	return sendKeys(c)
}

func nowPlaying() (string, string, bool) {
	if !has("playerctl") {
		return "", "", false
	}
	out, err := output("playerctl", "metadata", "--format", "{{status}}\n{{title}}\n{{artist}}")
	p := strings.SplitN(out, "\n", 3)
	if err != nil || len(p) < 2 {
		return "", "", false
	}
	return p[1], strings.Join(p[2:], ""), p[0] == "Playing"
}

var pct = regexp.MustCompile(`(\d+)%`)

func getVolume() int {
	if has("wpctl") {
		if out, err := output("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"); err == nil {
			if f := strings.Fields(out); len(f) >= 2 {
				if v, err := strconv.ParseFloat(f[1], 64); err == nil {
					return min(100, int(v*100+.5))
				}
			}
		}
	}
	if has("pactl") {
		if out, err := output("pactl", "get-sink-volume", "@DEFAULT_SINK@"); err == nil {
			if m := pct.FindStringSubmatch(out); m != nil {
				v, _ := strconv.Atoi(m[1])
				return min(100, v)
			}
		}
	}
	return -1
}

func setVolume(v int) error {
	if has("wpctl") {
		if _, err := output("wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", fmt.Sprintf("%d%%", v)); err == nil {
			return nil
		}
	}
	if has("pactl") {
		_, err := output("pactl", "set-sink-volume", "@DEFAULT_SINK@", fmt.Sprintf("%d%%", v))
		return err
	}
	return errors.New("Volume needs PipeWire or PulseAudio")
}

func micMuted() *bool {
	if has("wpctl") {
		if out, err := output("wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"); err == nil && strings.HasPrefix(out, "Volume") {
			m := strings.Contains(out, "MUTED")
			return &m
		}
	}
	if has("pactl") {
		if out, err := output("pactl", "get-source-mute", "@DEFAULT_SOURCE@"); err == nil {
			m := strings.HasSuffix(out, "yes")
			return &m
		}
	}
	return nil
}

func toggleMic() error {
	if has("wpctl") {
		if _, err := output("wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"); err == nil {
			return nil
		}
	}
	if has("pactl") {
		_, err := output("pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle")
		return err
	}
	return errors.New("Mic control needs PipeWire or PulseAudio")
}

var lastIdle, lastTotal float64

func cpuPercent() int {
	sample := func() (idle, total float64) {
		b, _ := os.ReadFile("/proc/stat")
		line, _, _ := strings.Cut(string(b), "\n")
		for i, f := range strings.Fields(line) {
			if i == 0 || i > 8 {
				continue // guest time is already part of user time
			}
			v, _ := strconv.ParseFloat(f, 64)
			total += v
			if i == 4 || i == 5 {
				idle += v
			}
		}
		return
	}
	if lastTotal == 0 {
		lastIdle, lastTotal = sample()
		time.Sleep(250 * time.Millisecond)
	}
	idle, total := sample()
	d := total - lastTotal
	p := percent(d-(idle-lastIdle), d)
	lastIdle, lastTotal = idle, total
	return p
}

func memPercent() int {
	b, _ := os.ReadFile("/proc/meminfo")
	v := map[string]float64{}
	for _, l := range strings.Split(string(b), "\n") {
		if f := strings.Fields(l); len(f) >= 2 {
			v[f[0]], _ = strconv.ParseFloat(f[1], 64)
		}
	}
	return percent(v["MemTotal:"]-v["MemAvailable:"], v["MemTotal:"])
}
