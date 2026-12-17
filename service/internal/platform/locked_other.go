//go:build !windows

package platform

// Locked cannot tell yet on Mac and Linux, so buttons keep working there.
func Locked() bool { return false }
