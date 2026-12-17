package platform

import (
	"errors"
	"syscall"
	"time"
	"unsafe"
)

// The current song, from the same place as the media controls in Windows. Needs Windows 10 version 1809.

var (
	combase              = syscall.NewLazyDLL("combase.dll")
	getActivationFactory = combase.NewProc("RoGetActivationFactory")
	createString         = combase.NewProc("WindowsCreateString")
	deleteString         = combase.NewProc("WindowsDeleteString")
	stringBuffer         = combase.NewProc("WindowsGetStringRawBuffer")

	idSessionManagerStatics = guid(0x2050C4EE, 0x11A0, 0x57DE, 0xAE, 0xD7, 0xC9, 0x7C, 0x70, 0x33, 0x82, 0x45)
	idAsyncInfo             = guid(0x00000036, 0, 0, 0xC0, 0, 0, 0, 0, 0, 0, 0x46)

	media    thread
	sessions *object // the session manager, only used on the media thread
)

const (
	// function numbers, from Windows.Media.winmd
	requestManager   = 6
	currentSession   = 6
	mediaProperties  = 7
	playbackInfo     = 9
	togglePlay       = 20
	propertyTitle    = 6
	propertyArtist   = 9
	playbackStatus   = 7
	asyncStatus      = 7
	asyncResults     = 8
	statusPlaying    = 4
	asyncStarted     = 0
	asyncCompleted   = 1
	maxSongCharacter = 120
)

func manager() (*object, error) {
	if sessions != nil {
		return sessions, nil
	}
	if err := getActivationFactory.Find(); err != nil {
		return nil, err
	}
	name := syscall.StringToUTF16("Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager")
	var class uintptr
	if r, _, _ := createString.Call(uintptr(unsafe.Pointer(&name[0])), uintptr(len(name)-1), uintptr(unsafe.Pointer(&class))); int32(r) < 0 {
		return nil, hresult(r)
	}
	defer deleteString.Call(class)
	var factory *object
	r, _, _ := getActivationFactory.Call(class, uintptr(unsafe.Pointer(idSessionManagerStatics)), uintptr(unsafe.Pointer(&factory)))
	if int32(r) < 0 {
		return nil, hresult(r)
	}
	defer factory.release()
	var err error
	sessions, err = wait(factory, requestManager)
	return sessions, err
}

// wait starts something that finishes later, and gives back its result.
func wait(o *object, n int) (*object, error) {
	op, err := o.get(n)
	if err != nil {
		return nil, err
	}
	if op == nil {
		return nil, errors.New("Windows gave no answer")
	}
	defer op.release()
	info, err := op.as(idAsyncInfo)
	if err != nil {
		return nil, err
	}
	defer info.release()
	var status int32
	for end := time.Now().Add(2 * time.Second); ; time.Sleep(2 * time.Millisecond) {
		if err := info.call(asyncStatus, uintptr(unsafe.Pointer(&status))); err != nil {
			return nil, err
		}
		if status != asyncStarted {
			break
		}
		if time.Now().After(end) {
			return nil, errSlow
		}
	}
	if status != asyncCompleted {
		return nil, errors.New("Windows could not finish")
	}
	return op.get(asyncResults)
}

// withSession runs f with the media app Windows considers current, or not at all if there is none.
func withSession(f func(*object) error) error {
	m, err := manager()
	if err != nil {
		return err
	}
	s, err := m.get(currentSession)
	if err != nil {
		m.release()
		sessions = nil // ask for a new one next time
		return err
	}
	if s == nil {
		return nil
	}
	defer s.release()
	return f(s)
}

func NowPlaying() (Song, error) {
	got := make(chan Song, 1)
	err := media.do(func() error {
		var song Song
		err := withSession(func(s *object) error {
			info, err := s.get(playbackInfo)
			if err != nil || info == nil {
				return err
			}
			defer info.release()
			var status int32
			if err := info.call(playbackStatus, uintptr(unsafe.Pointer(&status))); err != nil {
				return err
			}
			song.Playing = status == statusPlaying
			p, err := wait(s, mediaProperties)
			if err != nil || p == nil {
				return err
			}
			defer p.release()
			song.Title, song.Artist = p.text(propertyTitle), p.text(propertyArtist)
			if song.Title == "" {
				song.Title = "Unknown title"
			}
			return nil
		})
		got <- song
		return err
	})
	if err != nil {
		return Song{}, err
	}
	return <-got, nil
}

func TogglePlay() error {
	return media.do(func() error {
		return withSession(func(s *object) error {
			op, err := s.get(togglePlay)
			op.release()
			return err
		})
	})
}

// text reads a property that is a string.
func (o *object) text(n int) string {
	var h uintptr
	if o.call(n, uintptr(unsafe.Pointer(&h))) != nil || h == 0 {
		return ""
	}
	defer deleteString.Call(h)
	var size uint32
	r, _, _ := stringBuffer.Call(h, uintptr(unsafe.Pointer(&size)))
	if r == 0 || size == 0 {
		return ""
	}
	p := *(**uint16)(unsafe.Pointer(&r))
	t := []rune(syscall.UTF16ToString(unsafe.Slice(p, size)))
	if len(t) > maxSongCharacter {
		t = append(t[:maxSongCharacter-1], '…')
	}
	return string(t)
}
