package platform

import (
	"errors"
	"fmt"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"syscall"
	"unicode/utf8"
	"unsafe"
)

const (
	OSName = "Windows"
	OSKey  = "windows"
	ModKey = "ctrl"

	createNoWindow = 0x08000000
)

var (
	shell32         = syscall.NewLazyDLL("shell32.dll")
	ole32           = syscall.NewLazyDLL("ole32.dll")
	kernel32        = syscall.NewLazyDLL("kernel32.dll")
	shellExecuteEx  = shell32.NewProc("ShellExecuteExW")
	coInitializeEx  = ole32.NewProc("CoInitializeEx")
	coUninitialize  = ole32.NewProc("CoUninitialize")
	multiByteToWide = kernel32.NewProc("MultiByteToWideChar")
)

// Background stops a console window from appearing. Programs with their own window still show it.
func Background(c *exec.Cmd) {
	c.SysProcAttr = &syscall.SysProcAttr{CreationFlags: createNoWindow}
}

// Open looks in PATH first, then lets Windows find it, which covers installed apps such as "chrome".
func Open(args []string, dir string) error {
	program := args[0]
	if p, err := exec.LookPath(program); err == nil {
		program = p
		// Tools such as VS Code's "code" are scripts. Started the usual way they would flash a console.
		if ext := strings.ToLower(filepath.Ext(p)); ext == ".cmd" || ext == ".bat" {
			cmd := exec.Command(p, args[1:]...)
			Background(cmd)
			return start(cmd, dir)
		}
	}
	escaped := make([]string, 0, len(args))
	for _, a := range args[1:] {
		escaped = append(escaped, syscall.EscapeArg(a))
	}
	err := shellOpen(program, strings.Join(escaped, " "), dir)
	if errors.Is(err, syscall.ERROR_FILE_NOT_FOUND) || errors.Is(err, syscall.ERROR_PATH_NOT_FOUND) {
		return notFound(args[0])
	}
	if err != nil {
		return fmt.Errorf("Windows could not open %s: %v", args[0], err)
	}
	return nil
}

func OpenURL(url string) error { return shellOpen(url, "", "") }

// shellExecuteInfo matches SHELLEXECUTEINFOW.
type shellExecuteInfo struct {
	size         uint32
	mask         uint32
	window       uintptr
	verb         *uint16
	file         *uint16
	params       *uint16
	dir          *uint16
	show         int32
	instance     uintptr
	idList       uintptr
	class        *uint16
	classKey     uintptr
	hotKey       uint32
	iconOrScreen uintptr
	process      uintptr
}

func shellOpen(file, params, dir string) error {
	comeForward()
	const (
		noAsync   = 0x100 // finish before returning, because this thread may end
		noUI      = 0x400 // report errors here instead of in a message box
		threaded  = 0x2
		noOLE1    = 0x4
		showUsual = 1
	)
	info := shellExecuteInfo{mask: noAsync | noUI, show: showUsual}
	info.size = uint32(unsafe.Sizeof(info))
	for _, s := range []struct {
		text string
		to   **uint16
	}{{"open", &info.verb}, {file, &info.file}, {params, &info.params}, {dir, &info.dir}} {
		if s.text == "" {
			continue
		}
		p, err := syscall.UTF16PtrFromString(s.text)
		if err != nil {
			return err
		}
		*s.to = p
	}
	// Some shell extensions need COM, which is set up per thread.
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	if r, _, _ := coInitializeEx.Call(0, threaded|noOLE1); int32(r) >= 0 {
		defer coUninitialize.Call()
	}
	if ok, _, err := shellExecuteEx.Call(uintptr(unsafe.Pointer(&info))); ok == 0 {
		return err
	}
	return nil
}

// Decode keeps UTF-8 and converts anything else from the console's older code page.
func Decode(b []byte) string {
	const oemCodePage = 1
	if len(b) == 0 || utf8.Valid(b) {
		return string(b)
	}
	in, n := uintptr(unsafe.Pointer(&b[0])), uintptr(len(b))
	size, _, _ := multiByteToWide.Call(oemCodePage, 0, in, n, 0, 0)
	if size == 0 {
		return strings.ToValidUTF8(string(b), "?")
	}
	wide := make([]uint16, size)
	multiByteToWide.Call(oemCodePage, 0, in, n, uintptr(unsafe.Pointer(&wide[0])), size)
	return syscall.UTF16ToString(wide)
}
