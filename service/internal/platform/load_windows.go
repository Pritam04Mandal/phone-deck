package platform

import "unsafe"

var (
	getSystemTimes = kernel32.NewProc("GetSystemTimes")
	memoryStatus   = kernel32.NewProc("GlobalMemoryStatusEx")
)

// CPUTimes counts since the computer started. Two readings give the load between them.
func CPUTimes() (busy, total uint64, err error) {
	// Each is a 64-bit count in two halves, low half first. Kernel time includes idle time.
	var idle, kernel, user uint64
	ok, _, e := getSystemTimes.Call(uintptr(unsafe.Pointer(&idle)), uintptr(unsafe.Pointer(&kernel)), uintptr(unsafe.Pointer(&user)))
	if ok == 0 {
		return 0, 0, e
	}
	return kernel + user - idle, kernel + user, nil
}

// memoryStatusEx matches MEMORYSTATUSEX.
type memoryStatusEx struct {
	size  uint32
	load  uint32 // percent in use
	bytes [7]uint64
}

func Memory() (int, error) {
	var m memoryStatusEx
	m.size = uint32(unsafe.Sizeof(m))
	if ok, _, err := memoryStatus.Call(uintptr(unsafe.Pointer(&m))); ok == 0 {
		return 0, err
	}
	return int(m.load), nil
}
