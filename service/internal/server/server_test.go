package server

import (
	"context"
	"crypto/tls"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/coder/websocket"

	"phonedeck/service/internal/activity"
	"phonedeck/service/internal/claude"
	"phonedeck/service/internal/config"
	"phonedeck/service/internal/identity"
	"phonedeck/service/internal/pairing"
	"phonedeck/service/internal/phones"
	"phonedeck/service/internal/platform"
	"phonedeck/service/internal/runner"
)

type rig struct {
	*Server
	t    *testing.T
	addr string
	mu   sync.Mutex
	ran  []string
}

func newRig(t *testing.T) *rig {
	dir := t.TempDir()
	os.WriteFile(filepath.Join(dir, "config.json"), []byte(`{"version":1,"name":"PC","pages":[{"name":"Dev","buttons":[
		{"id":"safe","label":"Safe","icon":"note","color":"blue","action":{"run":["secret-program","secret-arg"]}},
		{"id":"risky","label":"Risky","icon":"note","color":"dark","confirm":true,"action":{"run":["danger"]}}]}]}`), 0o600)
	cert, err := identity.Load(dir)
	if err != nil {
		t.Fatal(err)
	}
	store, err := phones.Open(dir)
	if err != nil {
		t.Fatal(err)
	}
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { ln.Close() })
	r := &rig{t: t, addr: ln.Addr().String()}
	r.Server = &Server{Dir: dir, Cert: cert, Phones: store, Codes: pairing.New(), Do: func(a config.Action) (runner.Result, error) {
		r.mu.Lock()
		defer r.mu.Unlock()
		r.ran = append(r.ran, a.Run[0])
		if a.Run[0] == "fails" {
			return runner.Result{Line: "oh no", Output: "first\noh no"}, errors.New("oh no")
		}
		return runner.Result{Line: "done"}, nil
	}}
	go r.Serve(ln)
	return r
}

func (r *rig) count() int { r.mu.Lock(); defer r.mu.Unlock(); return len(r.ran) }

type client struct {
	t  *testing.T
	ws *websocket.Conn
}

func (r *rig) dial(header http.Header) (*websocket.Conn, error) {
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	ws, _, err := websocket.Dial(ctx, "wss://"+r.addr+"/v1", &websocket.DialOptions{HTTPHeader: header, HTTPClient: &http.Client{
		Transport: &http.Transport{TLSClientConfig: &tls.Config{InsecureSkipVerify: true}}}})
	return ws, err
}

func (r *rig) connect(first string) *client {
	ws, err := r.dial(nil)
	if err != nil {
		r.t.Fatal(err)
	}
	r.t.Cleanup(func() { ws.CloseNow() })
	c := &client{r.t, ws}
	c.send(first)
	return c
}

func (c *client) send(s string) {
	if err := c.ws.Write(context.Background(), websocket.MessageText, []byte(s)); err != nil {
		c.t.Fatal(err)
	}
}

func (c *client) next() (out, string) {
	c.t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	_, b, err := c.ws.Read(ctx)
	if err != nil {
		c.t.Fatal(err)
	}
	var o out
	json.Unmarshal(b, &o)
	return o, string(b)
}

func (c *client) closed() bool {
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	_, _, err := c.ws.Read(ctx)
	return err != nil && ctx.Err() == nil
}

func (r *rig) pair() (id, key string, c *client) {
	code, _ := r.Codes.Create("serial", "Test phone")
	c = r.connect(`{"v":1,"type":"pair","code":"` + code + `"}`)
	o, _ := c.next()
	if o.Type != "paired" || o.Key == "" {
		r.t.Fatalf("not paired: %+v", o)
	}
	return o.Phone, o.Key, c
}

func hello(id, key string) string {
	return `{"v":1,"type":"hello","phone":"` + id + `","key":"` + key + `"}`
}

func TestPairPressReconnectRemove(t *testing.T) {
	r := newRig(t)
	id, key, c := r.pair()
	deck, raw := c.next()
	if deck.Type != "deck" || deck.Name != "PC" || deck.Pages[0].Buttons[0].Label != "Safe" {
		t.Fatalf("%s", raw)
	}
	for _, s := range []string{"secret", "danger", "action", "run"} {
		if strings.Contains(raw, s) {
			t.Errorf("the deck tells the phone about %q", s)
		}
	}
	c.send(`{"v":1,"type":"press","id":"safe"}`)
	if o, _ := c.next(); o.State != "ok" || o.ID != "safe" || r.count() != 1 {
		t.Errorf("%+v", o)
	}
	c.send(`{"v":1,"type":"press","id":"nope","run":["calc"]}`)
	if o, _ := c.next(); o.State != "failed" || r.count() != 1 {
		t.Errorf("%+v", o)
	}

	again := r.connect(hello(id, key))
	if o, _ := again.next(); o.Type != "deck" {
		t.Fatalf("reconnect: %+v", o)
	}
	if _, err := r.Phones.Remove(id); err != nil {
		t.Fatal(err)
	}
	r.Disconnect(id)
	if o, _ := again.next(); o.Type != "refused" || o.Reason != "not_paired" {
		t.Errorf("%+v", o)
	}
	if !again.closed() {
		t.Error("a removed phone stayed connected")
	}
	late := r.connect(hello(id, key))
	if o, _ := late.next(); o.Type != "refused" || o.Reason != "not_paired" {
		t.Errorf("a removed phone got back in: %+v", o)
	}
}

func TestStrangersAreRefused(t *testing.T) {
	r := newRig(t)
	id, _, _ := r.pair()
	for _, first := range []string{
		`{"v":1,"type":"press","id":"safe"}`,
		hello(id, "wrong"), hello("", ""),
		`{"v":1,"type":"pair","code":"wrong"}`, `{"v":1,"type":"pair"}`,
		`{"v":9,"type":"hello"}`,
	} {
		c := r.connect(first)
		if o, _ := c.next(); o.Type != "refused" {
			t.Errorf("%s: %+v", first, o)
		}
		if !c.closed() {
			t.Errorf("%s: still connected", first)
		}
	}
	if r.count() != 0 {
		t.Error("a stranger ran something")
	}
	if ws, err := r.dial(http.Header{"Origin": {"https://evil.example"}}); err == nil {
		ws.CloseNow()
		t.Error("a web page could connect")
	}
}

func TestResultsAndPerSystemButtons(t *testing.T) {
	r := newRig(t)
	other := "mac"
	if platform.OSKey == "mac" {
		other = "linux"
	}
	set := func(label string) {
		os.WriteFile(filepath.Join(r.Dir, "config.json"), []byte(`{"version":1,"name":"PC","pages":[{"name":"P","buttons":[
			{"id":"own","label":"`+label+`","action":{"run":["general"]},"`+platform.OSKey+`":{"run":["fails"]}},
			{"id":"other","label":"Other","`+other+`":{"run":["x"]}}]}]}`), 0o600)
	}
	set("Before")
	_, _, c := r.pair()
	if o, _ := c.next(); len(o.Pages[0].Buttons) != 1 {
		t.Errorf("a button for another system was sent: %+v", o)
	}
	c.send(`{"v":1,"type":"press","id":"own"}`)
	o, raw := c.next()
	if o.State != "failed" || o.Line != "oh no" || o.Output != "first\noh no" || r.ran[0] != "fails" {
		t.Errorf("%+v", o)
	}
	if strings.Contains(raw, "fails") {
		t.Error("the result tells the phone the command")
	}
	c.send(`{"v":1,"type":"press","id":"other"}`)
	if o, _ := c.next(); o.State != "failed" || r.count() != 1 {
		t.Errorf("%+v", o)
	}
	c.next() // the deck again, because the phone asked for a button it should not have

	set("After")
	os.Chtimes(filepath.Join(r.Dir, "config.json"), time.Now(), time.Now().Add(time.Minute))
	if o, _ := c.next(); o.Type != "deck" || o.Pages[0].Buttons[0].Label != "After" {
		t.Errorf("an edited config did not reach the phone: %+v", o)
	}
}

func TestReorder(t *testing.T) {
	r := newRig(t)
	set := `{"version":1,"name":"PC","pages":[{"name":"P","buttons":[
		{"id":"a","label":"A","action":{"run":["x"]}},{"id":"b","label":"B","action":{"run":["y"]}}]}]}`
	os.WriteFile(filepath.Join(r.Dir, "config.json"), []byte(set), 0o600)
	_, _, c := r.pair()
	c.next()
	c.send(`{"v":1,"type":"reorder","page":0,"ids":["b","evil"]}`)
	if o, _ := c.next(); o.Type != "deck" || o.Pages[0].Buttons[0].ID != "a" {
		t.Errorf("%+v", o)
	}
	c.send(`{"v":1,"type":"reorder","page":0,"ids":["b","a"],"buttons":[{"id":"b","action":{"run":["evil"]}}]}`)
	if o, _ := c.next(); o.Type != "deck" || o.Pages[0].Buttons[0].ID != "b" {
		t.Errorf("%+v", o)
	}
	if b, _ := os.ReadFile(filepath.Join(r.Dir, "config.json")); strings.Contains(string(b), "evil") {
		t.Error("a phone changed more than the order")
	}
}

func TestTilesAndActivity(t *testing.T) {
	r := newRig(t)
	r.Log = activity.Open(r.Dir)
	var mu sync.Mutex
	var did []string
	say := func(s string) { mu.Lock(); did = append(did, s); mu.Unlock() }
	r.Tiles = Tiles{
		SetVolume:  func(n int) error { say(fmt.Sprint("volume ", n)); return nil },
		SetMic:     func(m bool) error { say(fmt.Sprint("mic ", m)); return errors.New("no microphone") },
		TogglePlay: func() error { say("play"); return nil },
	}
	_, _, c := r.pair()
	c.next()
	c.send(`{"v":1,"type":"live","on":true}`)
	if o, raw := c.next(); o.Type != "status" || o.Live == nil || strings.Contains(raw, "pages") {
		t.Errorf("%s", raw)
	}
	for _, m := range []string{`"volume","level":250`, `"volume","level":-5`, `"mic","muted":true`, `"media"`, `"live","on":false`} {
		c.send(`{"v":1,"type":` + m + `}`)
	}
	c.send(`{"v":1,"type":"press","id":"gone"}`) // answered last, so everything before it is done
	trouble := ""
	for {
		o, _ := c.next()
		if o.Type == "trouble" {
			trouble = o.Line
		}
		if o.Type == "result" {
			break
		}
	}
	if trouble != "no microphone" {
		t.Error("the phone was not told why the microphone failed:", trouble)
	}
	mu.Lock()
	defer mu.Unlock()
	if got := strings.Join(did, ", "); got != "volume 100, volume 0, mic true, play" {
		t.Error(got)
	}
	list, err := r.Log.Recent(10)
	if err != nil || len(list) != 2 || list[0].Button != "Mic muted" || list[0].OK || list[0].Line != "no microphone" || !list[1].OK {
		t.Errorf("%+v %v", list, err)
	}
}

func TestSecondTapIsEnforcedHere(t *testing.T) {
	r := newRig(t)
	_, _, c := r.pair()
	c.next() // deck
	c.send(`{"v":1,"type":"press","id":"risky","confirmed":true}`)
	if o, _ := c.next(); o.State != "confirm" || r.count() != 0 {
		t.Fatalf("ran without a first tap: %+v", o)
	}
	c.send(`{"v":1,"type":"press","id":"risky","confirmed":true}`)
	if o, _ := c.next(); o.State != "ok" || r.count() != 1 {
		t.Fatalf("%+v", o)
	}
	k := &conn{armed: map[string]time.Time{"risky": time.Now().Add(-5 * time.Second)}}
	if k.confirm("risky", true) {
		t.Error("a second tap after 4 seconds counted")
	}
}

// Everything the desktop window can ask for is ignored when a phone sends it.
func TestPhonesCannotUseTheDesktopChannel(t *testing.T) {
	r := newRig(t)
	_, _, c := r.pair()
	before, _ := os.ReadFile(filepath.Join(r.Dir, "config.json"))
	for _, cmd := range []string{"save", "try", "state", "remove", "remove-all", "pause", "quit", "templates", "activity", "clear-activity"} {
		c.send(`{"v":1,"type":"` + cmd + `","cmd":"` + cmd + `","arg":"on","body":{"run":["danger"],"pages":[]}}`)
	}
	c.send(`{"v":1,"type":"press","id":"safe"}`)
	for {
		o, raw := c.next()
		if o.Type == "result" {
			if o.State != "ok" {
				t.Fatal(raw)
			}
			break
		}
		if o.Type != "deck" {
			t.Fatalf("a phone got an answer: %s", raw)
		}
	}
	after, _ := os.ReadFile(filepath.Join(r.Dir, "config.json"))
	if string(after) != string(before) || r.Paused() || len(r.Phones.List()) != 1 || r.count() != 1 {
		t.Fatal("a phone changed something")
	}
}

func TestPauseStopsEveryButton(t *testing.T) {
	r := newRig(t)
	_, _, c := r.pair()
	r.Pause(true)
	c.send(`{"v":1,"type":"press","id":"safe"}`)
	for {
		if o, raw := c.next(); o.Type == "result" {
			if o.State != "failed" || o.Line != "Paused on the computer" {
				t.Fatal(raw)
			}
			break
		}
	}
	if r.count() != 0 {
		t.Fatal("it ran")
	}
}

func TestLockedComputerRunsNothing(t *testing.T) {
	r := newRig(t)
	locked := true
	r.Locked = func() bool { return locked }
	_, _, c := r.pair()
	press := func() out {
		c.send(`{"v":1,"type":"press","id":"safe"}`)
		for {
			if o, _ := c.next(); o.Type == "result" {
				return o
			}
		}
	}
	if o := press(); o.State != "failed" || o.Line != "The computer is locked" || r.count() != 0 {
		t.Fatalf("%+v", o)
	}
	e, _ := config.Current(r.Dir)
	e.WorkWhenLocked = true
	if err := config.Apply(r.Dir, e); err != nil {
		t.Fatal(err)
	}
	if o := press(); o.State != "ok" || r.count() != 1 {
		t.Fatalf("%+v", o)
	}
}

func TestNewsReachesEveryPhone(t *testing.T) {
	r := newRig(t)
	n := claude.News{Kind: "done", Title: "Claude finished in app", Line: "All tests pass"}
	if r.Tell(n) != 0 {
		t.Fatal("told someone without a phone")
	}
	_, _, c := r.pair()
	if r.Tell(n) != 1 {
		t.Fatal("the phone was not told")
	}
	for {
		if o, raw := c.next(); o.Type == "news" {
			if o.News == nil || *o.News != n {
				t.Fatal(raw)
			}
			return
		}
	}
}
