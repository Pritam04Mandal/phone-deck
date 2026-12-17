// Phone Deck service: lets a paired phone press buttons that run on this computer.
package main

import (
	"context"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"log"
	"net"
	"os"
	"os/signal"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"

	"phonedeck/service/internal/activity"
	"phonedeck/service/internal/admin"
	"phonedeck/service/internal/claude"
	"phonedeck/service/internal/config"
	"phonedeck/service/internal/control"
	"phonedeck/service/internal/identity"
	"phonedeck/service/internal/pairing"
	"phonedeck/service/internal/phones"
	"phonedeck/service/internal/platform"
	"phonedeck/service/internal/runner"
	"phonedeck/service/internal/server"
	"phonedeck/service/internal/usb"
)

const version = "0.2.0"

const usage = `Phone Deck

  phonedeck                 start the service
  phonedeck pair            pair the phone that is plugged in
  phonedeck phones          list paired phones
  phonedeck remove <phone>  remove a phone by name or id
  phonedeck activity [n]    show the last n presses, or 20
  phonedeck template <name> add ready-made pages, such as gaming
  phonedeck reset-buttons   go back to the starter buttons, keeping a copy of yours

Options go before the command:
`

func main() {
	dir := flag.String("config", "", "folder for config.json, phones.json and identity (default: your user config folder)")
	port := flag.Int("port", 47800, "port on this computer and on the phone")
	adb := flag.String("adb", "adb", "the adb program")
	device := flag.String("device", "", "which phone to pair, if several are plugged in")
	flag.Usage = func() { fmt.Fprint(os.Stderr, usage); flag.PrintDefaults() }
	flag.Parse()
	log.SetFlags(log.Ltime)

	if err := start(*dir, *port, *adb, *device); err != nil {
		fmt.Fprintln(os.Stderr, "Error:", err)
		os.Exit(1)
	}
}

func start(dir string, port int, adb, device string) error {
	if dir == "" {
		base, err := os.UserConfigDir()
		if err != nil {
			return err
		}
		dir = filepath.Join(base, "phonedeck")
	}
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return err
	}
	show := func(s string) { fmt.Println(s) }
	switch cmd := flag.Arg(0); cmd {
	case "":
		return serve(dir, port, adb)
	case "pair":
		err := control.Call(dir, control.Request{Cmd: "pair", Arg: device}, show)
		if errors.Is(err, control.ErrNotRunning) {
			return errors.New("Phone Deck is not running. Start it in another window first")
		}
		return err
	case "phones", "remove":
		if cmd == "remove" && flag.NArg() != 2 {
			return errors.New("say which phone, for example: phonedeck remove \"My phone\"")
		}
		r := control.Request{Cmd: cmd, Arg: flag.Arg(1)}
		err := control.Call(dir, r, show)
		if errors.Is(err, control.ErrNotRunning) {
			// Nothing is using the file, so it is safe to change it directly.
			store, err := phones.Open(dir)
			if err != nil {
				return err
			}
			return admin.Manage(store, nil, r, show)
		}
		return err
	case "claude":
		tellPhones(dir)
		return nil
	case "activity":
		n := 20
		if flag.NArg() > 1 {
			var err error
			if n, err = strconv.Atoi(flag.Arg(1)); err != nil || n < 1 {
				return errors.New("say how many, for example: phonedeck activity 50")
			}
		}
		return showActivity(dir, n, show)
	case "template":
		if flag.NArg() != 2 {
			return errors.New("say which one: " + strings.Join(config.Templates(), ", "))
		}
		if err := config.EnsureExists(dir); err != nil {
			return err
		}
		added, kept, err := config.AddTemplate(dir, flag.Arg(1))
		if err != nil {
			return err
		}
		show("Added: " + strings.Join(added, ", ") + ". The phone shows them within a few seconds.")
		show("Your buttons from before are in " + kept)
		return nil
	case "reset-buttons":
		kept, err := config.Reset(dir)
		if err != nil {
			return err
		}
		if kept != "" {
			show("Your old buttons are in " + kept)
		}
		show("The starter buttons are ready.")
		return nil
	default:
		flag.Usage()
		return fmt.Errorf("unknown command %q", cmd)
	}
}

func serve(dir string, port int, adb string) error {
	ctl, err := control.Listen(dir)
	if err != nil {
		return err
	}
	defer ctl.Close()
	cert, err := identity.Load(dir)
	if err != nil {
		return err
	}
	store, err := phones.Open(dir)
	if err != nil {
		return err
	}
	if err := config.EnsureExists(dir); err != nil {
		return err
	}
	if err := config.Upgrade(dir); err != nil {
		return err
	}
	cfg, err := config.Load(dir)
	if err != nil {
		return err
	}
	// Only this computer can reach 127.0.0.1. Phones get here through the USB cable.
	ln, err := net.Listen("tcp", net.JoinHostPort("127.0.0.1", strconv.Itoa(port)))
	if err != nil {
		return err
	}
	defer ln.Close()

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	record := activity.Open(dir)
	go tidy(ctx, record)
	s := &server.Server{
		Dir: dir, Cert: cert, Phones: store, Codes: pairing.New(), Do: press(dir), Log: record,
		Tiles:  server.Tiles{SetVolume: platform.SetVolume, SetMic: platform.SetMic, TogglePlay: platform.TogglePlay},
		Locked: platform.Locked,
	}
	s.Live.Engines = func() []string {
		if c, err := config.Load(dir); err == nil && c.Containers != "" {
			return []string{c.Containers}
		}
		return config.Engines
	}
	w := &usb.Watcher{ADB: adb, Port: port}
	go w.Run(ctx)
	desk := &admin.Admin{Server: s, USB: w, Version: version, Quit: stop, Claude: claudeHooks(dir)}
	go control.Serve(ctl, func(r control.Request, reply func(control.Reply)) error {
		return desk.Handle(ctx, r, reply)
	})

	log.Printf("Phone Deck is running on %s. USB only, port %d.", cfg.Name, port)
	log.Printf("Settings: %s", dir)
	if len(store.List()) == 0 {
		log.Print("No phone is paired yet. Plug one in, then run: phonedeck pair")
	}
	failed := make(chan error, 1)
	go func() { failed <- s.Serve(ln) }()
	select {
	case err := <-failed:
		return err
	case <-ctx.Done():
		log.Print("Stopped")
		return nil
	}
}

// press does what a button says, with the settings as they are at that moment.
func press(dir string) func(config.Action) (runner.Result, error) {
	return func(a config.Action) (runner.Result, error) {
		c, err := config.Load(dir)
		if err != nil {
			return runner.Result{}, err
		}
		shots, err := c.ScreenshotFolder()
		if err != nil {
			return runner.Result{}, err
		}
		return runner.Do(a, shots)
	}
}

// tellPhones is what Claude Code starts. It says nothing and never fails, because Claude Code would take that as an
// answer or show it as an error. Phone Deck may well not be running.
func tellPhones(dir string) {
	if n, ok, err := claude.Read(os.Stdin); err == nil && ok {
		b, _ := json.Marshal(n)
		control.Call(dir, control.Request{Cmd: "news", Body: b}, func(string) {})
	}
}

func claudeHooks(dir string) claude.Hooks {
	h := claude.Hooks{Backup: filepath.Join(dir, "claude-settings.before.json"), Args: []string{"claude"}}
	h.File, _ = claude.SettingsFile()
	h.Exe, _ = os.Executable()
	if base, err := os.UserConfigDir(); err != nil || dir != filepath.Join(base, "phonedeck") {
		h.Args = []string{"-config", dir, "claude"}
	}
	return h
}

// tidy removes old activity when the service starts and every hour after that.
func tidy(ctx context.Context, record *activity.Log) {
	for {
		if err := record.Prune(); err != nil {
			log.Printf("Could not tidy the activity log: %v", err)
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(time.Hour):
		}
	}
}

func showActivity(dir string, n int, show func(string)) error {
	list, err := activity.Open(dir).Recent(n)
	if err != nil {
		return err
	}
	if len(list) == 0 {
		show("Nothing was pressed in the last 7 days.")
	}
	for _, e := range list {
		result := "Worked"
		if !e.OK {
			result = "Failed"
		}
		line := fmt.Sprintf("%s  %-16s  %-12s  %s  %5.1f s  %s",
			e.Time.Local().Format("2 Jan 15:04:05"), e.Button, e.Phone, result, float64(e.MS)/1000, e.Line)
		show(strings.TrimSpace(line))
	}
	return nil
}
