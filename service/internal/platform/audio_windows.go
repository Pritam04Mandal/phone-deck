package platform

import (
	"math"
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
	calls     = 2 // role: call apps

	// IAudioEndpointVolume
	setLevel = 7
	getLevel = 9
	setMute  = 14
	getMute  = 15
)

// endpoint runs f with the volume control of the default device. The default can change at any time, so it is
// looked up again each time.
func endpoint(flow, role uintptr, f func(*object) error) error {
	var devices, device, control *object
	r, _, _ := coCreateInstance.Call(uintptr(unsafe.Pointer(classDeviceEnumerator)), 0, inProcess,
		uintptr(unsafe.Pointer(idDeviceEnumerator)), uintptr(unsafe.Pointer(&devices)))
	if int32(r) < 0 {
		return hresult(r)
	}
	defer devices.release()
	if err := devices.call(4, flow, role, uintptr(unsafe.Pointer(&device))); err != nil {
		return err
	}
	defer device.release()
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

// Mic says whether the microphone is muted. Windows can use a different one for calls, so it only counts as
// muted when both are.
func Mic() (muted bool, err error) {
	got := make(chan bool, 2)
	err = audio.do(func() error {
		return microphones(func(c *object) error {
			var m int32
			err := c.call(getMute, uintptr(unsafe.Pointer(&m)))
			got <- m != 0
			return err
		})
	})
	if err != nil {
		return false, err
	}
	return <-got && <-got, nil
}

func SetMic(muted bool) error {
	var m uintptr
	if muted {
		m = 1
	}
	return audio.do(func() error {
		return microphones(func(c *object) error { return c.call(setMute, m, 0) })
	})
}

func microphones(f func(*object) error) error {
	if err := endpoint(recording, everyday, f); err != nil {
		return err
	}
	return endpoint(recording, calls, f)
}
