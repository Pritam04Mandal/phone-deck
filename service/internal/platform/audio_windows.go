package platform

import (
	"errors"
	"math"
	"syscall"
	"unsafe"
)

// Volume and microphone through Windows Core Audio.

var (
	coCreateInstance = ole32.NewProc("CoCreateInstance")

	classDeviceEnumerator = guid(0xBCDE0395, 0xE52F, 0x467C, 0x8E, 0x3D, 0xC4, 0x57, 0x92, 0x91, 0x69, 0x2E)
	idDeviceEnumerator    = guid(0xA95664D2, 0x9614, 0x4F35, 0xA7, 0x46, 0xDE, 0x8D, 0xB6, 0x36, 0x17, 0xE6)
	idEndpointVolume      = guid(0x5CDF2C82, 0x841E, 0x4546, 0x97, 0x22, 0x0C, 0xF7, 0x40, 0x78, 0x22, 0x9A)

	audio thread
)

const (
	inProcess = 1
	speakers  = 0 // data flow
	recording = 1
	everyday  = 0 // role: most apps

	// IAudioEndpointVolume
	setLevel = 7
	getLevel = 9
	setMute  = 14
	getMute  = 15
)

// endpoint runs f with the volume control of the default device. The default can change at any time, so it is
// looked up again each time.
func endpoint(flow, role uintptr, f func(*object) error) error {
	devices, err := audioDevices()
	if err != nil {
		return err
	}
	defer devices.release()
	var device *object
	if err := devices.call(4, flow, role, uintptr(unsafe.Pointer(&device))); err != nil {
		return err
	}
	defer device.release()
	return withControl(device, f)
}

func audioDevices() (*object, error) {
	var devices *object
	r, _, _ := coCreateInstance.Call(uintptr(unsafe.Pointer(classDeviceEnumerator)), 0, inProcess,
		uintptr(unsafe.Pointer(idDeviceEnumerator)), uintptr(unsafe.Pointer(&devices)))
	if int32(r) < 0 {
		return nil, hresult(r)
	}
	return devices, nil
}

func withControl(device *object, f func(*object) error) error {
	var control *object
	if err := device.call(3, uintptr(unsafe.Pointer(idEndpointVolume)), inProcess, 0, uintptr(unsafe.Pointer(&control))); err != nil {
		return err
	}
	defer control.release()
	return f(control)
}

func Volume() (level int, muted bool, err error) {
	type answer struct {
		level int
		muted bool
	}
	var a answer
	got := make(chan answer, 1) // not a shared variable, because a slow answer may come after the time limit
	err = audio.do(func() error {
		return endpoint(speakers, everyday, func(c *object) error {
			var f float32
			var m int32
			if err := c.call(getLevel, uintptr(unsafe.Pointer(&f))); err != nil {
				return err
			}
			if err := c.call(getMute, uintptr(unsafe.Pointer(&m))); err != nil {
				return err
			}
			got <- answer{int(math.Round(float64(f) * 100)), m != 0}
			return nil
		})
	})
	if err == nil {
		a = <-got
	}
	return a.level, a.muted, err
}

// SetVolume takes 0 to 100. Turning it up also ends mute, like the slider in Windows.
func SetVolume(level int) error {
	f := float32(min(max(level, 0), 100)) / 100
	return audio.do(func() error {
		return endpoint(speakers, everyday, func(c *object) error {
			// Go puts the first four arguments in the number registers too, so this reaches a float parameter.
			if err := c.call(setLevel, uintptr(math.Float32bits(f)), 0); err != nil {
				return err
			}
			if level > 0 {
				return c.call(setMute, 0, 0)
			}
			return nil
		})
	})
}

// Apps can use any microphone, not only the default one, so the microphone is muted only when all of them are.

// mutedHere holds the microphones SetMic muted. Only used on the audio thread.
var mutedHere = map[string]bool{}

var (
	errNoMic   = errors.New("No microphone was found")
	errMicLive = errors.New("A microphone could not be muted")
	coTaskFree = ole32.NewProc("CoTaskMemFree")
)

// microphones runs f for every microphone that is plugged in and switched on.
func microphones(f func(id string, c *object) error) error {
	devices, err := audioDevices()
	if err != nil {
		return err
	}
	defer devices.release()
	const active = 1
	var list *object
	if err := devices.call(3, recording, active, uintptr(unsafe.Pointer(&list))); err != nil {
		return err
	}
	defer list.release()
	var n uint32
	if err := list.call(3, uintptr(unsafe.Pointer(&n))); err != nil {
		return err
	}
	if n == 0 {
		return errNoMic
	}
	var all error
	for i := range uintptr(n) {
		all = errors.Join(all, func() error {
			var device *object
			if err := list.call(4, i, uintptr(unsafe.Pointer(&device))); err != nil {
				return err
			}
			defer device.release()
			id, err := deviceID(device)
			if err != nil {
				return err
			}
			return withControl(device, func(c *object) error { return f(id, c) })
		}())
	}
	return all
}

func deviceID(device *object) (string, error) {
	var p *uint16
	if err := device.call(5, uintptr(unsafe.Pointer(&p))); err != nil {
		return "", err
	}
	defer coTaskFree.Call(uintptr(unsafe.Pointer(p)))
	n := 0
	for *(*uint16)(unsafe.Add(unsafe.Pointer(p), n*2)) != 0 {
		n++
	}
	return syscall.UTF16ToString(unsafe.Slice(p, n)), nil
}

func isMuted(c *object) (bool, error) {
	var m int32
	err := c.call(getMute, uintptr(unsafe.Pointer(&m)))
	return m != 0, err
}

func allMuted() (bool, error) {
	all := true
	err := microphones(func(_ string, c *object) error {
		m, err := isMuted(c)
		all = all && m
		return err
	})
	return all, err
}

func Mic() (muted bool, err error) {
	got := make(chan bool, 1)
	err = audio.do(func() error {
		m, err := allMuted()
		got <- m
		return err
	})
	if err != nil {
		return false, err
	}
	return <-got, nil
}

// SetMic mutes every microphone. Turning them on again leaves alone the ones that were already muted before.
func SetMic(muted bool) error {
	return audio.do(func() error {
		if muted {
			err := microphones(func(id string, c *object) error {
				if m, err := isMuted(c); err != nil || m {
					return err
				}
				mutedHere[id] = true
				return c.call(setMute, 1, 0)
			})
			if errors.Is(err, errNoMic) {
				return err
			}
			// What Windows says now counts, not whether the calls seemed to work.
			if all, again := allMuted(); err != nil || again != nil || !all {
				return errMicLive
			}
			return nil
		}
		var standard string
		endpointID(&standard)
		known := len(mutedHere) > 0 // false after a restart of the service, or when Windows muted them itself
		err := microphones(func(id string, c *object) error {
			if known && !mutedHere[id] && id != standard {
				return nil
			}
			return c.call(setMute, 0, 0)
		})
		if err == nil {
			clear(mutedHere)
		}
		return err
	})
}

// endpointID finds the default microphone.
func endpointID(id *string) {
	devices, err := audioDevices()
	if err != nil {
		return
	}
	defer devices.release()
	var device *object
	if devices.call(4, recording, everyday, uintptr(unsafe.Pointer(&device))) != nil {
		return
	}
	defer device.release()
	*id, _ = deviceID(device)
}
