package admin

import (
	"fmt"

	"phonedeck/service/internal/control"
	"phonedeck/service/internal/phones"
	"phonedeck/service/internal/server"
)

// Manage lists or removes phones. s is nil when the service is not running.
func Manage(store *phones.Store, s *server.Server, r control.Request, say func(string)) error {
	switch r.Cmd {
	case "phones":
		list := store.List()
		if len(list) == 0 {
			say("No phones are paired.")
		}
		for _, p := range list {
			say(fmt.Sprintf("%s  id %s  paired %s", p.Name, p.ID, p.Paired.Local().Format("2 Jan 2006 15:04")))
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
		say("Removed " + p.Name + ". It can no longer press buttons.")
		return nil
	}
	return fmt.Errorf("unknown command %q", r.Cmd)
}
