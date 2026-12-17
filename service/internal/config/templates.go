package config

import (
	"embed"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"time"
)

//go:embed templates/*.json
var templates embed.FS

// Templates lists the ready-made sets of pages.
func Templates() []string {
	files, _ := templates.ReadDir("templates")
	var names []string
	for _, f := range files {
		names = append(names, strings.TrimSuffix(f.Name(), ".json"))
	}
	return names
}

func templatePages(name string) (pages []Page, err error) {
	if !slices.Contains(Templates(), name) {
		return nil, fmt.Errorf("there is no template %q. Choose from: %s", name, strings.Join(Templates(), ", "))
	}
	b, err := templates.ReadFile("templates/" + name + ".json")
	if err != nil {
		return nil, err
	}
	return pages, json.Unmarshal(b, &pages)
}

// AddTemplate puts the pages of a template after the existing ones, and keeps a copy of the old file.
func AddTemplate(dir, name string) (added []string, kept string, err error) {
	pages, err := templatePages(name)
	if err != nil {
		return nil, "", err
	}
	changing.Lock()
	defer changing.Unlock()
	c, old, err := read(dir)
	if err != nil {
		return nil, "", err
	}
	used := map[string]bool{}
	have := map[string]bool{}
	for _, p := range c.Pages {
		have[p.Name] = true
		for _, b := range p.Buttons {
			used[b.ID] = true
		}
	}
	for _, p := range pages {
		if have[p.Name] {
			continue
		}
		for i := range p.Buttons {
			id := p.Buttons[i].ID
			for n := 2; used[p.Buttons[i].ID]; n++ {
				p.Buttons[i].ID = fmt.Sprint(id, n)
			}
			used[p.Buttons[i].ID] = true
		}
		c.Pages = append(c.Pages, p)
		added = append(added, p.Name)
	}
	if len(added) == 0 {
		return nil, "", errors.New("you already have these pages")
	}
	kept = filepath.Join(dir, "config.before-"+time.Now().Format("2006-01-02-150405")+".json")
	if err := os.WriteFile(kept, old, 0o600); err != nil {
		return nil, "", err
	}
	return added, kept, save(dir, c)
}
