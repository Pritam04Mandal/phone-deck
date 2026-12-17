package platform

import "runtime"

// HasSensors is false where the live tiles would all be empty. The phone then leaves them out.
const HasSensors = runtime.GOOS == "windows"

// What the live tiles show. Each system reads these in its own sensors file:
//
//	CPUTimes()            busy and total time since the computer started
//	Memory()              percent in use
//	Volume() SetVolume()  the speakers
//	Mic() SetMic()        the microphone
//	NowPlaying() TogglePlay()

// Song is what a media app says it is playing. An empty Title means nothing is open.
type Song struct {
	Title   string `json:"title"`
	Artist  string `json:"artist"`
	Playing bool   `json:"playing"`
}
