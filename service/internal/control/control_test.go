package control

import (
	"errors"
	"testing"
)

func TestControl(t *testing.T) {
	dir := t.TempDir()
	if err := Call(dir, Request{Cmd: "x"}, nil); !errors.Is(err, ErrNotRunning) {
		t.Fatal(err)
	}
	ln, err := Listen(dir)
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()
	go Serve(ln, func(r Request, reply func(Reply)) error {
		reply(Reply{Text: "got " + r.Cmd + " " + r.Arg})
		if r.Cmd == "bad" {
			return errors.New("no")
		}
		return nil
	})
	if _, err := Listen(dir); err == nil {
		t.Error("a second service started on the same folder")
	}
	var got string
	if err := Call(dir, Request{Cmd: "hi", Arg: "there"}, func(s string) { got = s }); err != nil || got != "got hi there" {
		t.Error(got, err)
	}
	if err := Call(dir, Request{Cmd: "bad"}, func(string) {}); err == nil || err.Error() != "no" {
		t.Error(err)
	}
}
