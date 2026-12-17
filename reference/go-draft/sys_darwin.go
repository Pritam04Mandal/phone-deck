package main

import (
	"errors"
	"fmt"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
)

func prepareConsole()        {}
func hideWindow(_ *exec.Cmd) {}
func openURL(u string) error { _, err := output("open", u); return err }

func script(s string) (string, error) { return output("osascript", "-e", s) }

func openApp(names []string) error {
	for _, n := range names {
		if _, err := output("open", "-a", n); err == nil {
			return nil
		}
	}
	return fmt.Errorf("Not installed: %s", strings.Join(names, ", "))
}

func sendKeys(c chord) error {
	if strings.HasPrefix(c.name, "volume") || c.key.mac < 0 {
		return errors.New("That key does not exist on a Mac")
	}
	names := map[string]string{"ctrl": "control down", "alt": "option down", "shift": "shift down", "super": "command down"}
	var mods []string
	for _, m := range c.mods {
		mods = append(mods, names[m])
	}
	s := fmt.Sprintf(`tell application "System Events" to key code %d`, c.key.mac)
	if len(mods) > 0 {
		s += " using {" + strings.Join(mods, ", ") + "}"
	}
	if _, err := script(s); err != nil {
		if strings.Contains(err.Error(), "not allowed") || strings.Contains(err.Error(), "1002") {
			return errors.New("Allow your terminal in System Settings, Privacy & Security, Accessibility")
		}
		return err
	}
	return nil
}

// player returns whichever of Spotify or Music is already open.
func player() string {
	for _, p := range []string{"Spotify", "Music"} {
		if _, err := output("pgrep", "-x", p); err == nil {
			return p
		}
	}
	return ""
}

func mediaKey(what string) error {
	p := player()
	if p == "" {
		return errors.New("Open Spotify or Music first")
	}
	cmd := map[string]string{"playpause": "playpause", "next": "next track", "previous": "previous track"}[what]
	_, err := script(fmt.Sprintf(`tell application "%s" to %s`, p, cmd))
	return err
}

func nowPlaying() (string, string, bool) {
	p := player()
	if p == "" {
		return "", "", false
	}
	out, err := script(fmt.Sprintf(`tell application "%s" to return (player state as text) & linefeed & (name of current track) & linefeed & (artist of current track)`, p))
	f := strings.SplitN(out, "\n", 3)
	if err != nil || len(f) < 3 {
		return "", "", false
	}
	return f[1], f[2], f[0] == "playing"
}

func number(s string, err error) int {
	v, e := strconv.Atoi(s)
	if err != nil || e != nil {
		return -1 // some outputs, such as HDMI, report "missing value"
	}
	return v
}

func getVolume() int { return number(script("output volume of (get volume settings)")) }

func setVolume(v int) error {
	_, err := script(fmt.Sprintf("set volume output volume %d", v))
	return err
}

func micMuted() *bool {
	v := number(script("input volume of (get volume settings)"))
	if v < 0 {
		return nil
	}
	m := v == 0
	return &m
}

var micLevel = 75

func toggleMic() error {
	v := number(script("input volume of (get volume settings)"))
	if v < 0 {
		return errors.New("This mic has no volume control")
	}
	to := micLevel
	if v > 0 {
		micLevel, to = v, 0
	}
	_, err := script(fmt.Sprintf("set volume input volume %d", to))
	return err
}

var (
	idleRe = regexp.MustCompile(`([\d.]+)% idle`)
	freeRe = regexp.MustCompile(`free percentage: (\d+)%`)
)

func cpuPercent() int {
	// The first sample is an average since boot, so take the second.
	out, err := output("top", "-l", "2", "-n", "0", "-s", "1")
	m := idleRe.FindAllStringSubmatch(out, -1)
	if err != nil || len(m) == 0 {
		return -1
	}
	idle, _ := strconv.ParseFloat(m[len(m)-1][1], 64)
	return percent(100-idle, 100)
}

func memPercent() int {
	out, err := output("memory_pressure", "-Q")
	m := freeRe.FindStringSubmatch(out)
	if err != nil || m == nil {
		return -1
	}
	free, _ := strconv.Atoi(m[1])
	return 100 - free
}
