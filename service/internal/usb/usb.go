// Package usb finds phones through adb and gives them a way back to this computer.
package usb

import (
	"bufio"
	"context"
	"errors"
	"fmt"
	"io"
	"log"
	"net/url"
	"os/exec"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"

	"phonedeck/service/internal/platform"
)

// Activity is the app's screen that receives the pairing link.
const Activity = "app.phonedeck/.MainActivity"

type Device struct {
	Serial string
	State  string // "device" when ready, "unauthorized" until the phone allows this computer
	Model  string
}

type Watcher struct {
	ADB  string
	Port int

	mu      sync.Mutex
	devices map[string]Device
	works   bool
}

// Works says whether adb was found and is answering.
func (w *Watcher) Works() bool {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.works
}

func (w *Watcher) setWorks(v bool) {
	w.mu.Lock()
	w.works = v
	w.mu.Unlock()
}

// Run follows adb until ctx ends, restarting it if it stops.
func (w *Watcher) Run(ctx context.Context) {
	problem := ""
	for ctx.Err() == nil {
		err := w.follow(ctx)
		w.setWorks(false)
		w.update(ctx, nil)
		if ctx.Err() != nil {
			return
		}
		if s := fmt.Sprint(err); s != problem {
			problem = s
			log.Printf("USB: adb stopped (%v). Trying again every few seconds.", err)
		}
		select {
		case <-ctx.Done():
		case <-time.After(3 * time.Second):
		}
	}
}

func (w *Watcher) follow(ctx context.Context) error {
	// Starting the adb server on its own first keeps its messages out of the device list.
	if _, err := w.adb(ctx, "start-server"); err != nil {
		return err
	}
	cmd := exec.CommandContext(ctx, w.ADB, "track-devices", "-l")
	platform.Background(cmd)
	out, err := cmd.StdoutPipe()
	if err != nil {
		return err
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	defer cmd.Wait()
	defer cmd.Process.Kill()
	r := bufio.NewReader(out)
	for {
		list, err := readList(r)
		if err != nil {
			return err
		}
		w.setWorks(true)
		w.update(ctx, list)
	}
}

// readList reads one update: four hex digits with the length, then one device per line.
func readList(r io.Reader) ([]Device, error) {
	head := make([]byte, 4)
	if _, err := io.ReadFull(r, head); err != nil {
		return nil, err
	}
	n, err := strconv.ParseUint(string(head), 16, 16)
	if err != nil {
		return nil, fmt.Errorf("adb sent something unexpected: %q", head)
	}
	body := make([]byte, n)
	if _, err := io.ReadFull(r, body); err != nil {
		return nil, err
	}
	return parse(string(body)), nil
}

func parse(s string) []Device {
	var list []Device
	for _, line := range strings.Split(s, "\n") {
		f := strings.Fields(line)
		if len(f) < 2 {
			continue
		}
		d := Device{Serial: f[0], State: f[1]}
		for _, x := range f[2:] {
			if m, ok := strings.CutPrefix(x, "model:"); ok {
				d.Model = strings.ReplaceAll(m, "_", " ")
			}
		}
		list = append(list, d)
	}
	return list
}

func (w *Watcher) update(ctx context.Context, list []Device) {
	next := map[string]Device{}
	for _, d := range list {
		next[d.Serial] = d
	}
	w.mu.Lock()
	old := w.devices
	w.devices = next
	w.mu.Unlock()
	for _, d := range list {
		if old[d.Serial].State == d.State {
			continue
		}
		switch d.State {
		case "device":
			go func() {
				if err := w.reverse(ctx, d.Serial); err != nil {
					log.Printf("USB: %s is plugged in, but adb could not connect it: %v", d.name(), err)
					return
				}
				log.Printf("USB: %s is plugged in and ready", d.name())
			}()
		case "unauthorized":
			log.Printf("USB: %s is waiting. Unlock the phone and tap Allow.", d.name())
		}
	}
	for serial, d := range old {
		if _, still := next[serial]; !still {
			log.Printf("USB: %s was unplugged", d.name())
		}
	}
}

func (d Device) name() string {
	if d.Model != "" {
		return d.Model
	}
	return d.Serial
}

// reverse makes the phone's own localhost port lead to this computer.
func (w *Watcher) reverse(ctx context.Context, serial string) error {
	port := "tcp:" + strconv.Itoa(w.Port)
	var err error
	for range 4 { // a phone that was just plugged in may need a moment
		if _, err = w.adb(ctx, "-s", serial, "reverse", port, port); err == nil {
			return nil
		}
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(time.Second):
		}
	}
	return err
}

// List returns every phone that is plugged in.
func (w *Watcher) List() []Device {
	w.mu.Lock()
	defer w.mu.Unlock()
	list := []Device{}
	for _, d := range w.devices {
		d.Model = d.name()
		list = append(list, d)
	}
	slices.SortFunc(list, func(a, b Device) int { return strings.Compare(a.Serial, b.Serial) })
	return list
}

// Pick returns the phone to pair with. An empty serial means the only one plugged in.
func (w *Watcher) Pick(serial string) (Device, error) {
	w.mu.Lock()
	defer w.mu.Unlock()
	var ready []Device
	waiting := false
	for _, d := range w.devices {
		if serial != "" && d.Serial != serial {
			continue
		}
		if d.State == "device" {
			ready = append(ready, d)
		} else {
			waiting = true
		}
	}
	switch {
	case len(ready) == 1:
		return ready[0], nil
	case len(ready) > 1:
		var s []string
		for _, d := range ready {
			s = append(s, d.Serial+" ("+d.name()+")")
		}
		return Device{}, errors.New("more than one phone is plugged in, choose one with -device: " + strings.Join(s, ", "))
	case waiting:
		return Device{}, errors.New("the phone has not allowed this computer yet. Unlock it and tap Allow")
	}
	return Device{}, errors.New("no phone found. Plug it in and turn on USB debugging")
}

// OpenPairing starts the app on the phone with the pairing link.
func (w *Watcher) OpenPairing(ctx context.Context, d Device, fingerprint, code, computer string) error {
	if err := w.reverse(ctx, d.Serial); err != nil {
		return err
	}
	q := url.Values{"v": {"1"}, "port": {strconv.Itoa(w.Port)}, "fp": {fingerprint}, "code": {code}, "name": {computer}}
	// The phone's own shell reads this line. url.Values escapes quotes, so the link cannot break out of them.
	link := "'phonedeck://pair?" + q.Encode() + "'"
	out, err := w.adb(ctx, "-s", d.Serial, "shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", link, "-n", Activity)
	if err != nil {
		return err
	}
	if strings.Contains(out, "does not exist") {
		return errors.New("the Phone Deck app is not installed on this phone")
	}
	if strings.Contains(out, "Error") {
		return errors.New("the phone could not open the Phone Deck app")
	}
	return nil
}

func (w *Watcher) adb(ctx context.Context, args ...string) (string, error) {
	ctx, cancel := context.WithTimeout(ctx, 15*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, w.ADB, args...)
	cmd.WaitDelay = time.Second
	platform.Background(cmd)
	b, err := cmd.CombinedOutput()
	s := strings.TrimSpace(string(b))
	if errors.Is(err, exec.ErrWaitDelay) {
		err = nil // adb finished; the server it started still held the pipe
	}
	if err != nil && s != "" {
		// The arguments are left out on purpose: they can hold a pairing code.
		return s, errors.New(s)
	}
	return s, err
}
