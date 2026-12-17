package platform

import (
	"encoding/binary"
	"errors"
	"image"
	"os"
	"path/filepath"
	"runtime"
	"syscall"
	"time"
	"unsafe"
)

var (
	gdi32  = syscall.NewLazyDLL("gdi32.dll")
	dwmapi = syscall.NewLazyDLL("dwmapi.dll")

	knownFolderPath = shell32.NewProc("SHGetKnownFolderPath")
	taskMemFree     = ole32.NewProc("CoTaskMemFree")
	lstrlen         = kernel32.NewProc("lstrlenW")
	moveMemory      = kernel32.NewProc("RtlMoveMemory")
	globalAlloc     = kernel32.NewProc("GlobalAlloc")
	globalFree      = kernel32.NewProc("GlobalFree")
	globalLock      = kernel32.NewProc("GlobalLock")
	globalUnlock    = kernel32.NewProc("GlobalUnlock")

	setThreadDPI      = user32.NewProc("SetThreadDpiAwarenessContext")
	getForeground     = user32.NewProc("GetForegroundWindow")
	getWindowRect     = user32.NewProc("GetWindowRect")
	monitorFromWindow = user32.NewProc("MonitorFromWindow")
	getMonitorInfo    = user32.NewProc("GetMonitorInfoW")
	getSystemMetrics  = user32.NewProc("GetSystemMetrics")
	getDC             = user32.NewProc("GetDC")
	releaseDC         = user32.NewProc("ReleaseDC")
	openClipboard     = user32.NewProc("OpenClipboard")
	closeClipboard    = user32.NewProc("CloseClipboard")
	emptyClipboard    = user32.NewProc("EmptyClipboard")
	setClipboardData  = user32.NewProc("SetClipboardData")
	registerFormat    = user32.NewProc("RegisterClipboardFormatW")
	windowAttribute   = dwmapi.NewProc("DwmGetWindowAttribute")

	createCompatibleDC = gdi32.NewProc("CreateCompatibleDC")
	deleteDC           = gdi32.NewProc("DeleteDC")
	createDIBSection   = gdi32.NewProc("CreateDIBSection")
	selectObject       = gdi32.NewProc("SelectObject")
	deleteObject       = gdi32.NewProc("DeleteObject")
	bitBlt             = gdi32.NewProc("BitBlt")

	folderScreenshots = guid(0xB7BEDE81, 0xDF94, 0x4682, 0xA7, 0xD8, 0x57, 0xA5, 0x26, 0x20, 0xB8, 0x6F)
)

var errNoPicture = errors.New("Windows did not allow a screenshot")

// ScreenshotFolder is where Windows itself puts them, usually Pictures\Screenshots. It may not exist yet.
func ScreenshotFolder() (string, error) {
	const dontVerify = 0x4000
	var p uintptr
	r, _, _ := knownFolderPath.Call(uintptr(unsafe.Pointer(folderScreenshots)), dontVerify, 0, uintptr(unsafe.Pointer(&p)))
	defer taskMemFree.Call(p)
	if int32(r) < 0 || p == 0 {
		home, err := os.UserHomeDir()
		return filepath.Join(home, "Pictures", "Screenshots"), err
	}
	n, _, _ := lstrlen.Call(p)
	path := make([]uint16, n+1)
	moveMemory.Call(uintptr(unsafe.Pointer(&path[0])), p, n*2)
	return syscall.UTF16ToString(path), nil
}

type rect struct{ left, top, right, bottom int32 }

// Screenshot takes the screen of the window in front, every screen, or only that window.
func Screenshot(what string) (*image.NRGBA, error) {
	// Without this, Windows gives sizes as if every screen had a scale of 100%. It is set per thread.
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	if setThreadDPI.Find() == nil {
		perMonitor := ^uintptr(3) // -4
		was, _, _ := setThreadDPI.Call(perMonitor)
		defer setThreadDPI.Call(was)
	}
	r, err := area(what)
	if err != nil {
		return nil, err
	}
	return grab(r)
}

func area(what string) (rect, error) {
	metric := func(n uintptr) int32 { v, _, _ := getSystemMetrics.Call(n); return int32(v) }
	// The whole desktop, over all screens.
	x, y := metric(76), metric(77)
	all := rect{x, y, x + metric(78), y + metric(79)}
	if what == "all" {
		return all, nil
	}
	front, _, _ := getForeground.Call()
	if what == "window" {
		if front == 0 {
			return rect{}, errors.New("There is no window in front")
		}
		var r rect
		// The visible edge. GetWindowRect adds an invisible border.
		const visible = 9
		if h, _, _ := windowAttribute.Call(front, visible, uintptr(unsafe.Pointer(&r)), unsafe.Sizeof(r)); int32(h) < 0 {
			if ok, _, err := getWindowRect.Call(front, uintptr(unsafe.Pointer(&r))); ok == 0 {
				return rect{}, err
			}
		}
		r = rect{max(r.left, all.left), max(r.top, all.top), min(r.right, all.right), min(r.bottom, all.bottom)}
		if r.right <= r.left || r.bottom <= r.top {
			return rect{}, errors.New("The window in front cannot be seen")
		}
		return r, nil
	}
	const mainIfNone = 1
	monitor, _, _ := monitorFromWindow.Call(front, mainIfNone)
	info := struct {
		size       uint32
		full, work rect
		flags      uint32
	}{}
	info.size = uint32(unsafe.Sizeof(info))
	if ok, _, _ := getMonitorInfo.Call(monitor, uintptr(unsafe.Pointer(&info))); ok == 0 {
		return rect{}, errNoPicture
	}
	return info.full, nil
}

// bitmapInfo matches BITMAPINFOHEADER.
type bitmapInfo struct {
	size          uint32
	width, height int32
	planes, bits  uint16
	compression   uint32
	bytes         uint32
	perMeter      [2]int32
	colours       [2]uint32
}

func grab(r rect) (*image.NRGBA, error) {
	w, h := r.right-r.left, r.bottom-r.top
	screen, _, _ := getDC.Call(0)
	if screen == 0 {
		return nil, errNoPicture
	}
	defer releaseDC.Call(0, screen)
	memory, _, _ := createCompatibleDC.Call(screen)
	if memory == 0 {
		return nil, errNoPicture
	}
	defer deleteDC.Call(memory)
	info := bitmapInfo{width: w, height: -h, planes: 1, bits: 32} // a negative height starts at the top
	info.size = uint32(unsafe.Sizeof(info))
	var pixels *byte
	bitmap, _, _ := createDIBSection.Call(memory, uintptr(unsafe.Pointer(&info)), 0, uintptr(unsafe.Pointer(&pixels)), 0, 0)
	if bitmap == 0 || pixels == nil {
		return nil, errNoPicture
	}
	defer deleteObject.Call(bitmap)
	was, _, _ := selectObject.Call(memory, bitmap)
	defer selectObject.Call(memory, was)
	const copyWithLayers = 0x00CC0020 | 0x40000000
	ok, _, _ := bitBlt.Call(memory, 0, 0, uintptr(w), uintptr(h), screen, uintptr(r.left), uintptr(r.top), copyWithLayers)
	if ok == 0 {
		return nil, errNoPicture
	}
	return opaque(unsafe.Slice(pixels, int(w)*int(h)*4), int(w), int(h)), nil
}

// CopyImage offers the picture twice: as a bitmap, which every app knows, and as a PNG, which some prefer.
func CopyImage(img *image.NRGBA, png []byte) error {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	// Another app may have the clipboard open for a moment.
	for tries := 0; ; tries++ {
		if ok, _, _ := openClipboard.Call(0); ok != 0 {
			break
		}
		if tries == 20 {
			return errors.New("Another app is using the clipboard")
		}
		time.Sleep(50 * time.Millisecond)
	}
	defer closeClipboard.Call()
	emptyClipboard.Call()
	const bitmap = 8 // CF_DIB
	if err := offer(bitmap, dib(img)); err != nil {
		return err
	}
	name, _ := syscall.UTF16PtrFromString("PNG")
	if format, _, _ := registerFormat.Call(uintptr(unsafe.Pointer(name))); format != 0 {
		offer(format, png) // the bitmap is there already, so this one may fail
	}
	return nil
}

func offer(format uintptr, b []byte) error {
	const moveable = 2
	m, _, err := globalAlloc.Call(moveable, uintptr(len(b)))
	if m == 0 {
		return err
	}
	p, _, _ := globalLock.Call(m)
	moveMemory.Call(p, uintptr(unsafe.Pointer(&b[0])), uintptr(len(b)))
	globalUnlock.Call(m)
	if ok, _, err := setClipboardData.Call(format, m); ok == 0 {
		globalFree.Call(m) // otherwise it belongs to Windows now
		return err
	}
	return nil
}

// dib is the picture as the clipboard wants it: a header, then the rows from the bottom up.
func dib(img *image.NRGBA) []byte {
	w, h := img.Rect.Dx(), img.Rect.Dy()
	head := bitmapInfo{width: int32(w), height: int32(h), planes: 1, bits: 32, bytes: uint32(w * h * 4)}
	const headSize = 40
	out := make([]byte, headSize, headSize+w*h*4)
	le := binary.LittleEndian
	le.PutUint32(out[0:], headSize)
	le.PutUint32(out[4:], uint32(head.width))
	le.PutUint32(out[8:], uint32(head.height))
	le.PutUint16(out[12:], head.planes)
	le.PutUint16(out[14:], head.bits)
	le.PutUint32(out[20:], head.bytes)
	for y := h - 1; y >= 0; y-- {
		row := img.Pix[y*img.Stride:][:w*4]
		for x := 0; x < len(row); x += 4 {
			out = append(out, row[x+2], row[x+1], row[x], 255)
		}
	}
	return out
}
