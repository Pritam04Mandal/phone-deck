package platform

var (
	openInputDesktop = user32.NewProc("OpenInputDesktop")
	closeDesktop     = user32.NewProc("CloseDesktop")
)

// Locked says whether the lock screen is showing. Programs of the user cannot open the desktop it runs on.
func Locked() bool {
	const switchDesktop = 0x0100
	h, _, _ := openInputDesktop.Call(0, 0, switchDesktop)
	if h == 0 {
		return true
	}
	closeDesktop.Call(h)
	return false
}
