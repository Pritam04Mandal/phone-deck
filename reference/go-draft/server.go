package main

import (
	"crypto/subtle"
	"encoding/json"
	"io/fs"
	"log"
	"net/http"
	"runtime"
	"strings"
)

type server struct {
	token, cfgPath string
	web            fs.FS
	stats          *collector
}

func (s *server) routes() http.Handler {
	mux := http.NewServeMux()
	mux.Handle("GET /", http.FileServerFS(s.web))
	mux.HandleFunc("GET /api/deck", s.deck)
	mux.HandleFunc("GET /api/status", func(w http.ResponseWriter, r *http.Request) { reply(w, 200, s.stats.get()) })
	mux.HandleFunc("POST /api/press", s.press)
	mux.HandleFunc("POST /api/volume", s.volume)
	mux.HandleFunc("POST /api/mic", s.mic)
	mux.HandleFunc("POST /api/media", s.media)
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("Referrer-Policy", "no-referrer")
		h.Set("Cache-Control", "no-store")
		// connect-src http: lets the page talk to your other computers running Phone Deck.
		h.Set("Content-Security-Policy", "default-src 'self'; connect-src 'self' http:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
		if strings.HasPrefix(r.URL.Path, "/api/") {
			// Any origin may ask, but nothing is answered without the token, and no cookies are used.
			h.Set("Access-Control-Allow-Origin", "*")
			h.Set("Access-Control-Allow-Headers", "Authorization, Content-Type")
			if r.Method == http.MethodOptions {
				w.WriteHeader(http.StatusNoContent)
				return
			}
			got := strings.TrimPrefix(r.Header.Get("Authorization"), "Bearer ")
			if subtle.ConstantTimeCompare([]byte(got), []byte(s.token)) != 1 {
				reply(w, 401, msg{Error: "Not paired"})
				return
			}
			r.Body = http.MaxBytesReader(w, r.Body, 4096)
		}
		mux.ServeHTTP(w, r)
	})
}

type msg struct {
	OK    string `json:"ok,omitempty"`
	Error string `json:"error,omitempty"`
}

func reply(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	json.NewEncoder(w).Encode(v)
}

func result(w http.ResponseWriter, what, out string, err error) {
	if err != nil {
		log.Printf("%s: failed: %v", what, err)
		reply(w, 200, msg{Error: err.Error()})
		return
	}
	log.Printf("%s: done", what)
	if out == "" {
		out = what
	}
	reply(w, 200, msg{OK: out})
}

// deck sends only what the phone needs to draw. Commands stay on this computer.
func (s *server) deck(w http.ResponseWriter, r *http.Request) {
	c, err := loadConfig(s.cfgPath)
	if err != nil {
		reply(w, 500, msg{Error: "config.json: " + err.Error()})
		return
	}
	type key struct {
		ID      string `json:"id"`
		Label   string `json:"label"`
		Icon    string `json:"icon"`
		Color   string `json:"color"`
		Confirm bool   `json:"confirm"`
	}
	type page struct {
		Name string `json:"name"`
		Keys []key  `json:"keys"`
	}
	out := struct {
		Name  string `json:"name"`
		OS    string `json:"os"`
		Pages []page `json:"pages"`
	}{Name: c.Name, OS: map[string]string{"darwin": "macOS", "windows": "Windows", "linux": "Linux"}[runtime.GOOS]}
	for _, p := range c.Pages {
		q := page{Name: p.Name, Keys: []key{}}
		for _, k := range p.Keys {
			q.Keys = append(q.Keys, key{k.ID, k.Label, k.Icon, k.Color, k.Confirm})
		}
		out.Pages = append(out.Pages, q)
	}
	reply(w, 200, out)
}

func read(w http.ResponseWriter, r *http.Request, v any) bool {
	if err := json.NewDecoder(r.Body).Decode(v); err != nil {
		reply(w, 400, msg{Error: "Bad request"})
		return false
	}
	return true
}

func (s *server) press(w http.ResponseWriter, r *http.Request) {
	var in struct {
		ID        string `json:"id"`
		Confirmed bool   `json:"confirmed"`
	}
	if !read(w, r, &in) {
		return
	}
	c, err := loadConfig(s.cfgPath)
	if err != nil {
		reply(w, 500, msg{Error: "config.json: " + err.Error()})
		return
	}
	k := c.find(in.ID)
	if k == nil {
		reply(w, 404, msg{Error: "That key is gone. Reload the page."})
		return
	}
	if k.Confirm && !in.Confirmed {
		reply(w, 409, msg{Error: "Tap again to run"})
		return
	}
	out, err := perform(k.action())
	result(w, k.Label, out, err)
}

func (s *server) volume(w http.ResponseWriter, r *http.Request) {
	var in struct {
		Set  *int   `json:"set"`
		Step string `json:"step"`
	}
	if !read(w, r, &in) {
		return
	}
	if in.Set != nil {
		result(w, "Volume", "", setVolume(min(100, max(0, *in.Set))))
	} else if in.Step == "up" || in.Step == "down" {
		_, err := perform(Action{Hotkey: "volume" + in.Step})
		result(w, "Volume "+in.Step, "", err)
	} else {
		reply(w, 400, msg{Error: "Bad request"})
		return
	}
	s.stats.refreshSoon()
}

func (s *server) mic(w http.ResponseWriter, r *http.Request) {
	result(w, "Mic", "", toggleMic())
	s.stats.refreshSoon()
}

func (s *server) media(w http.ResponseWriter, r *http.Request) {
	result(w, "Play / pause", "", mediaKey("playpause"))
	s.stats.refreshSoon()
}
