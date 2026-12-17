// Package server talks to phones: a WebSocket over TLS carrying small JSON messages.
package server

import (
	"context"
	"crypto/tls"
	"encoding/json"
	"errors"
	"log"
	"net"
	"net/http"
	"sync"
	"sync/atomic"
	"time"

	"github.com/coder/websocket"

	"phonedeck/service/internal/activity"
	"phonedeck/service/internal/claude"
	"phonedeck/service/internal/config"
	"phonedeck/service/internal/live"
	"phonedeck/service/internal/pairing"
	"phonedeck/service/internal/phones"
	"phonedeck/service/internal/platform"
	"phonedeck/service/internal/runner"
)

const (
	Version   = 1
	secondTap = 4 * time.Second
	maxBytes  = 4096 // the most a phone may send in one message
	pingEvery = 10 * time.Second
	maxAtOnce = 4               // buttons one phone may have running
	lookEvery = 2 * time.Second // how soon a change to config.json reaches the phone
)

// in is everything a phone can send. There is no field for a command, so none can be sent.
type in struct {
	V         int    `json:"v"`
	Type      string `json:"type"`
	Phone     string `json:"phone"`
	Key       string `json:"key"`
	Code      string `json:"code"`
	ID        string `json:"id"`
	Confirmed bool   `json:"confirmed"`
	// reorder: the button ids of one page, in their new order
	Page int      `json:"page"`
	IDs  []string `json:"ids"`
	// live: whether the phone shows the tiles. volume and mic: the new state
	On    bool `json:"on"`
	Level int  `json:"level"`
	Muted bool `json:"muted"`
}

type out struct {
	V     int    `json:"v"`
	Type  string `json:"type"`
	Phone string `json:"phone,omitempty"`
	Key   string `json:"key,omitempty"`
	// refused: not_paired, bad_code, version
	Reason string `json:"reason,omitempty"`
	// result: ok, failed, confirm
	ID    string `json:"id,omitempty"`
	State string `json:"state,omitempty"`
	Line  string `json:"line,omitempty"`
	// What a command printed, never the command itself, and how long it took.
	Output string `json:"output,omitempty"`
	MS     int64  `json:"ms,omitempty"`
	// deck
	Name  string `json:"name,omitempty"`
	OS    string `json:"os,omitempty"`
	Pages []page `json:"pages,omitempty"`
	Tiles bool   `json:"tiles,omitempty"` // this system can fill the live tiles
	// status
	Live *live.Status `json:"live,omitempty"`
	// news
	News *claude.News `json:"news,omitempty"`
}

type page struct {
	Name    string   `json:"name"`
	Buttons []button `json:"buttons"`
}

type button struct {
	ID      string `json:"id"`
	Label   string `json:"label"`
	Icon    string `json:"icon"`
	Color   string `json:"color"`
	Confirm bool   `json:"confirm,omitempty"`
}

type Server struct {
	Dir    string
	Cert   tls.Certificate
	Phones *phones.Store
	Codes  *pairing.Codes
	Do     func(config.Action) (runner.Result, error)
	Live   live.Board
	Log    *activity.Log
	Tiles  Tiles
	Locked func() bool // whether this computer is locked. Nil means it cannot tell

	mu     sync.Mutex
	live   map[*conn]bool
	paused atomic.Bool
}

// Pause stops every button and tile until it is called again with false. Phones stay connected.
func (s *Server) Pause(on bool) { s.paused.Store(on) }
func (s *Server) Paused() bool  { return s.paused.Load() }

var (
	errPaused = errors.New("Paused on the computer")
	errLocked = errors.New("The computer is locked")
)

// stopped says why nothing may run now, or nil.
func (s *Server) stopped(workWhenLocked bool) error {
	if s.Paused() {
		return errPaused
	}
	if !workWhenLocked && s.Locked != nil && s.Locked() {
		return errLocked
	}
	return nil
}

// Connected returns the ids of the phones that are connected now.
func (s *Server) Connected() map[string]bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	ids := map[string]bool{}
	for c := range s.live {
		ids[c.phone.ID] = true
	}
	return ids
}

// Tell shows a popup on every phone that is connected, and returns how many.
func (s *Server) Tell(n claude.News) int {
	s.mu.Lock()
	var list []*conn
	for c := range s.live {
		list = append(list, c)
	}
	s.mu.Unlock()
	for _, c := range list {
		go send(context.Background(), c, out{Type: "news", News: &n})
	}
	return len(list)
}

// Tiles is what the live tiles can change. None of it is kept in config.json.
type Tiles struct {
	SetVolume  func(level int) error
	SetMic     func(muted bool) error
	TogglePlay func() error
}

type conn struct {
	ws     *websocket.Conn
	cancel context.CancelFunc
	phone  phones.Phone
	mu     sync.Mutex
	armed  map[string]time.Time
	slots  chan struct{}
}

// Serve answers phones on ln until it is closed.
func (s *Server) Serve(ln net.Listener) error {
	srv := &http.Server{
		Handler:           s,
		ReadHeaderTimeout: 5 * time.Second,
		MaxHeaderBytes:    8 << 10,
		ErrorLog:          log.New(quiet{}, "", 0),
	}
	return srv.Serve(tls.NewListener(ln, &tls.Config{
		Certificates: []tls.Certificate{s.Cert},
		MinVersion:   tls.VersionTLS13,
		NextProtos:   []string{"http/1.1"},
	}))
}

// quiet drops "TLS handshake error" lines, which any port check would cause.
type quiet struct{}

func (quiet) Write(b []byte) (int, error) { return len(b), nil }

func (s *Server) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path != "/v1" {
		http.NotFound(w, r)
		return
	}
	// Accept refuses requests from web pages on other sites, so a browser cannot be used to get in.
	ws, err := websocket.Accept(w, r, nil)
	if err != nil {
		return
	}
	defer ws.CloseNow()
	ws.SetReadLimit(maxBytes)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	c := &conn{ws: ws, cancel: cancel, armed: map[string]time.Time{}, slots: make(chan struct{}, maxAtOnce)}

	if !s.welcome(ctx, c) {
		ws.Close(websocket.StatusPolicyViolation, "refused")
		return
	}
	defer s.forget(c)
	log.Printf("%s connected", c.phone.Name)
	defer log.Printf("%s disconnected", c.phone.Name)

	seen := config.Changed(s.Dir)
	if !s.sendDeck(ctx, c) {
		return
	}
	go keepAlive(ctx, c)
	stopLive := func() {}
	defer func() { stopLive() }()
	go s.followConfig(ctx, c, seen)
	for {
		m, err := read(ctx, c)
		if err != nil {
			return
		}
		switch m.Type {
		case "press":
			s.press(ctx, c, m)
		case "reorder":
			s.reorder(ctx, c, m)
		case "live":
			stopLive()
			stopLive = func() {}
			if m.On {
				var news <-chan live.Status
				news, stopLive = s.Live.Watch()
				go sendLive(ctx, c, news)
			}
		case "volume":
			s.tile(ctx, c, "", func() error { return s.Tiles.SetVolume(min(max(m.Level, 0), 100)) })
		case "mic":
			name := "Mic on"
			if m.Muted {
				name = "Mic muted"
			}
			s.tile(ctx, c, name, func() error { return s.Tiles.SetMic(m.Muted) })
		case "media":
			s.tile(ctx, c, "Play or pause", s.Tiles.TogglePlay)
		}
	}
}

// welcome reads the first message, which must prove the phone is paired or spend a pairing code.
func (s *Server) welcome(ctx context.Context, c *conn) bool {
	first, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	m, err := read(first, c)
	if err != nil {
		return false
	}
	refuse := func(reason string) bool {
		send(ctx, c, out{Type: "refused", Reason: reason})
		return false
	}
	if m.V != Version {
		return refuse("version")
	}
	switch m.Type {
	case "hello":
		p, ok := s.Phones.Check(m.Phone, m.Key)
		if !ok {
			log.Print("Refused a phone that is not paired")
			return refuse("not_paired")
		}
		c.phone = p
		s.remember(c)
	case "pair":
		t, ok := s.Codes.Use(m.Code)
		if !ok {
			log.Print("Refused a pairing code that is wrong, used or expired")
			return refuse("bad_code")
		}
		p, key, replaced, err := s.Phones.Add(t.Name, t.Device)
		if err != nil {
			log.Printf("Could not save the phone: %v", err)
			return refuse("not_saved")
		}
		for _, id := range replaced {
			s.Disconnect(id)
		}
		c.phone = p
		s.remember(c)
		if !send(ctx, c, out{Type: "paired", Phone: p.ID, Key: key}) {
			return false
		}
		log.Printf("Paired with %s", p.Name)
		close(t.Done)
	default:
		return refuse("not_paired")
	}
	// Covers a phone removed between the check and being remembered.
	if !s.stillPaired(c.phone.ID) {
		s.forget(c)
		return refuse("not_paired")
	}
	return true
}

func (s *Server) stillPaired(id string) bool {
	for _, p := range s.Phones.List() {
		if p.ID == id {
			return true
		}
	}
	return false
}

// sendDeck sends what the phone needs to draw. Actions stay on this computer.
func (s *Server) sendDeck(ctx context.Context, c *conn) bool {
	cfg, err := config.Load(s.Dir)
	if err != nil {
		log.Print(err)
		return send(ctx, c, out{Type: "problem", Line: "config.json on the computer has a mistake"})
	}
	o := out{Type: "deck", Name: cfg.Name, OS: platform.OSName, Tiles: platform.HasSensors}
	for _, p := range cfg.Pages {
		if p.Hidden {
			continue
		}
		q := page{Name: p.Name, Buttons: []button{}}
		for _, b := range p.Buttons {
			if b.Here() != nil { // leave out buttons meant for another system
				q.Buttons = append(q.Buttons, button{b.ID, b.Label, b.Icon, b.Color, b.Confirm})
			}
		}
		o.Pages = append(o.Pages, q)
	}
	return send(ctx, c, o)
}

// followConfig sends the buttons again when config.json is edited.
func (s *Server) followConfig(ctx context.Context, c *conn, seen time.Time) {
	for {
		select {
		case <-ctx.Done():
			return
		case <-time.After(lookEvery):
		}
		if now := config.Changed(s.Dir); !now.Equal(seen) {
			seen = now
			s.sendDeck(ctx, c)
		}
	}
}

// reorder is the only change a phone can make to config.json.
func (s *Server) reorder(ctx context.Context, c *conn, m in) {
	if err := config.Reorder(s.Dir, m.Page, m.IDs); err != nil {
		log.Printf("%s could not move a button: %v", c.phone.Name, err)
		s.sendDeck(ctx, c) // puts the phone back to what is saved
		return
	}
	log.Printf("%s moved a button", c.phone.Name)
}

// sendLive passes on the status until the connection ends. A watcher that was stopped just stays quiet.
func sendLive(ctx context.Context, c *conn, news <-chan live.Status) {
	for {
		select {
		case <-ctx.Done():
			return
		case now := <-news:
			send(ctx, c, out{Type: "status", Live: &now})
		}
	}
}

// tile does what a live tile asks, then reads the real state again, so the phone never shows a guess.
// Moving the volume has no name and is not written down, because one drag is many small steps.
func (s *Server) tile(ctx context.Context, c *conn, name string, do func() error) {
	began := time.Now()
	cfg, err := config.Load(s.Dir)
	if err = s.stopped(err == nil && cfg.WorkWhenLocked); err == nil {
		err = do()
	}
	s.Live.Refresh()
	if err != nil {
		send(ctx, c, out{Type: "trouble", Line: err.Error()})
	}
	if name == "" {
		return
	}
	s.record(c, activity.Entry{Button: name, OK: err == nil, MS: time.Since(began).Milliseconds()}, err)
}

// record writes a press to the activity log and to the window the service runs in.
func (s *Server) record(c *conn, e activity.Entry, err error) {
	if err != nil {
		e.Line = err.Error()
		log.Printf("%s pressed %s: failed: %v", c.phone.Name, e.Button, err)
	} else {
		log.Printf("%s pressed %s: ok", c.phone.Name, e.Button)
	}
	if s.Log == nil {
		return
	}
	e.Time, e.Phone, e.PhoneID = time.Now(), c.phone.Name, c.phone.ID
	if err := s.Log.Add(e); err != nil {
		log.Printf("Could not write to the activity log: %v", err)
	}
}

func (s *Server) press(ctx context.Context, c *conn, m in) {
	result := func(state, line string) {
		send(ctx, c, out{Type: "result", ID: m.ID, State: state, Line: line})
	}
	cfg, err := config.Load(s.Dir)
	if err != nil {
		log.Print(err)
		result("failed", "config.json on the computer has a mistake")
		return
	}
	if err := s.stopped(cfg.WorkWhenLocked); err != nil {
		result("failed", err.Error())
		return
	}
	b := cfg.Find(m.ID)
	if b == nil || b.Here() == nil {
		result("failed", "That button is gone")
		s.sendDeck(ctx, c)
		return
	}
	if b.Confirm && !c.confirm(b.ID, m.Confirmed) {
		result("confirm", "Tap again to run")
		return
	}
	select {
	case c.slots <- struct{}{}:
	default:
		result("failed", "Too many buttons are still running")
		return
	}
	go func() {
		defer func() { <-c.slots }()
		began := time.Now()
		r, err := s.Do(*b.Here())
		o := out{Type: "result", ID: m.ID, State: "ok", Line: r.Line, Output: r.Output, MS: time.Since(began).Milliseconds()}
		if err != nil {
			o.State, o.Line = "failed", err.Error()
		}
		s.record(c, activity.Entry{Button: b.Label, ID: b.ID, OK: err == nil, MS: o.MS, Line: o.Line, Output: o.Output}, err)
		send(ctx, c, o)
	}()
}

// confirm is the second-tap rule. A phone that claims "confirmed" without a first tap is not believed.
func (c *conn) confirm(id string, confirmed bool) bool {
	c.mu.Lock()
	defer c.mu.Unlock()
	first, ok := c.armed[id]
	if ok && confirmed && time.Since(first) <= secondTap {
		delete(c.armed, id)
		return true
	}
	c.armed[id] = time.Now()
	return false
}

func (s *Server) remember(c *conn) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.live == nil {
		s.live = map[*conn]bool{}
	}
	s.live[c] = true
}

func (s *Server) forget(c *conn) {
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.live, c)
}

// Disconnect tells a removed phone it is no longer paired and closes its connections.
func (s *Server) Disconnect(phoneID string) {
	s.mu.Lock()
	var list []*conn
	for c := range s.live {
		if c.phone.ID == phoneID {
			list = append(list, c)
		}
	}
	s.mu.Unlock()
	for _, c := range list {
		send(context.Background(), c, out{Type: "refused", Reason: "not_paired"})
		c.cancel()
	}
}

func keepAlive(ctx context.Context, c *conn) {
	for {
		select {
		case <-ctx.Done():
			return
		case <-time.After(pingEvery):
		}
		p, cancel := context.WithTimeout(ctx, pingEvery)
		err := c.ws.Ping(p)
		cancel()
		if err != nil {
			c.cancel()
			return
		}
	}
}

func read(ctx context.Context, c *conn) (in, error) {
	var m in
	_, b, err := c.ws.Read(ctx)
	if err != nil {
		return m, err
	}
	return m, json.Unmarshal(b, &m)
}

func send(ctx context.Context, c *conn, o out) bool {
	o.V = Version
	b, err := json.Marshal(o)
	if err != nil {
		return false
	}
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	return c.ws.Write(ctx, websocket.MessageText, b) == nil
}
