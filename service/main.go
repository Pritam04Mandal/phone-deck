// Phone Deck service: lets a paired phone press buttons that run on this computer.
package main

import (
	"context"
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
			return manage(store, nil, r, show)
		}
		return err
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
		Dir: dir, Cert: cert, Phones: store, Codes: pairing.New(), Do: runner.Do, Log: record,
		Tiles: server.Tiles{SetVolume: platform.SetVolume, SetMic: platform.SetMic, TogglePlay: platform.TogglePlay},
	}
	w := &usb.Watcher{ADB: adb, Port: port}
	go w.Run(ctx)
	go control.Serve(ctl, func(r control.Request, show func(string)) error {
		if r.Cmd == "pair" {
			return pair(ctx, s, w, r.Arg, show)
		}
		return manage(store, s, r, show)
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

func pair(ctx context.Context, s *server.Server, w *usb.Watcher, serial string, show func(string)) error {
	d, err := w.Pick(serial)
	if err != nil {
		return err
	}
	cfg, err := config.Load(s.Dir)
	if err != nil {
		return err
	}
	name := d.Model
	if name == "" {
		name = d.Serial
	}
	code, ticket := s.Codes.Create(d.Serial, name)
	if err := w.OpenPairing(ctx, d, identity.Fingerprint(s.Cert), code, cfg.Name); err != nil {
		s.Codes.Use(code)
		return err
	}
	show("Look at " + name + " and tap Pair.")
	select {
	case <-ticket.Done:
		show("Paired with " + name + ".")
		return nil
	case <-time.After(pairing.Lifetime):
		return errors.New("the pairing code expired. Run pair again")
	case <-ctx.Done():
		return errors.New("Phone Deck was stopped")
	}
}

func manage(store *phones.Store, s *server.Server, r control.Request, show func(string)) error {
	switch r.Cmd {
	case "phones":
		list := store.List()
		if len(list) == 0 {
			show("No phones are paired.")
		}
		for _, p := range list {
			show(fmt.Sprintf("%s  id %s  paired %s", p.Name, p.ID, p.Paired.Local().Format("2 Jan 2006 15:04")))
		}
		return nil
	case "remove":
		p, err := store.Remove(r.Arg)
		if err != nil {
			return err
		}
		if s != nil {
			s.Disconnect(p.ID)
		}
		show("Removed " + p.Name + ". It can no longer press buttons.")
		return nil
	}
	return fmt.Errorf("unknown command %q", r.Cmd)
}
