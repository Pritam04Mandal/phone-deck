//go:build !windows

package platform

import "errors"

// Phase 8 replaces these on Mac and Linux. Until then the tiles say "Not available".
var errNotYet = errors.New("not ready on " + OSName + " yet")

func CPUTimes() (busy, total uint64, err error) { return 0, 0, errNotYet }
func Memory() (int, error)                      { return 0, errNotYet }
func Volume() (int, bool, error)                { return 0, false, errNotYet }
func SetVolume(int) error                       { return errNotYet }
func Mic() (bool, error)                        { return false, errNotYet }
func SetMic(bool) error                         { return errNotYet }
func NowPlaying() (Song, error)                 { return Song{}, errNotYet }
func TogglePlay() error                         { return errNotYet }
