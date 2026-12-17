package main

import (
	"io/fs"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func setup(t *testing.T, cfg string) http.Handler {
	p := filepath.Join(t.TempDir(), "config.json")
	if err := os.WriteFile(p, []byte(cfg), 0o600); err != nil {
		t.Fatal(err)
	}
	web, _ := fs.Sub(webFiles, "web")
	return (&server{token: "secret", cfgPath: p, web: web, stats: &collector{}}).routes()
}

func call(h http.Handler, method, path, body, token string) *httptest.ResponseRecorder {
	r := httptest.NewRequest(method, path, strings.NewReader(body))
	if token != "" {
		r.Header.Set("Authorization", "Bearer "+token)
	}
	w := httptest.NewRecorder()
	h.ServeHTTP(w, r)
	return w
}

func TestAPI(t *testing.T) {
	h := setup(t, `{"pages":[{"name":"P","keys":[
		{"label":"Hi","run":["go","version"]},
		{"label":"Risky","confirm":true,"run":["go","version"]},
		{"label":"Todo","run":["git","pull"],"dir":"CHANGE_ME"},
		{"label":"Bad","run":["go","nonsense"]}]}]}`)
	for _, c := range []struct {
		method, path, body, token string
		status                    int
		want                      string
	}{
		{"GET", "/api/deck", "", "", 401, "Not paired"},
		{"GET", "/api/deck", "", "wrong", 401, "Not paired"},
		{"POST", "/api/press", `{"id":"P/Hi"}`, "", 401, "Not paired"},
		{"GET", "/api/deck", "", "secret", 200, `"label":"Hi"`},
		{"POST", "/api/press", `{"id":"P/Hi"}`, "secret", 200, "go version"},
		{"POST", "/api/press", `{"id":"P/Gone"}`, "secret", 404, "gone"},
		{"POST", "/api/press", `{"id":"P/Risky"}`, "secret", 409, "Tap again"},
		{"POST", "/api/press", `{"id":"P/Risky","confirmed":true}`, "secret", 200, "go version"},
		{"POST", "/api/press", `{"id":"P/Todo"}`, "secret", 200, "config.json first"},
		{"POST", "/api/press", `{"id":"P/Bad"}`, "secret", 200, `"error"`},
		{"POST", "/api/press", `nope`, "secret", 400, "Bad request"},
		{"OPTIONS", "/api/press", "", "", 204, ""},
		{"GET", "/", "", "", 200, "Phone Deck"},
	} {
		w := call(h, c.method, c.path, c.body, c.token)
		if w.Code != c.status || !strings.Contains(w.Body.String(), c.want) {
			t.Errorf("%s %s %s: got %d %s", c.method, c.path, c.body, w.Code, w.Body)
		}
	}
	if w := call(h, "GET", "/api/deck", "", "secret"); strings.Contains(w.Body.String(), "version") {
		t.Error("commands must not be sent to the phone")
	}
}

func TestConfig(t *testing.T) {
	load := func(s string) error {
		p := filepath.Join(t.TempDir(), "c.json")
		os.WriteFile(p, []byte(s), 0o600)
		_, err := loadConfig(p)
		return err
	}
	if err := load(defaultConfig); err != nil {
		t.Error("default config:", err)
	}
	for _, bad := range []string{`{`, `{"pages":[]}`,
		`{"pages":[{"name":"P","keys":[{"label":"x"}]}]}`,
		`{"pages":[{"name":"P","keys":[{"label":"x","hotkey":"ctrl+banana"}]}]}`,
		`{"pages":[{"name":"P","keys":[{"label":"x","hotkeyy":"a"}]}]}`} {
		if load(bad) == nil {
			t.Error("accepted bad config", bad)
		}
	}
}
