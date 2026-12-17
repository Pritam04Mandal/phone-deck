package claude

import (
	"bytes"
	"encoding/json"
	"errors"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"strings"
)

// Hooks adds this program to the settings of Claude Code, and takes it out again. Everything else in the file stays
// as it is, in the same order.
type Hooks struct {
	File   string // settings.json of Claude Code
	Backup string // where the file from before goes
	Exe    string // this program
	Args   []string
}

// events are when Claude Code should tell us, and the kinds of notification that mean it waits for an answer.
var events = []struct{ name, matcher string }{
	{"Stop", ""},
	{"StopFailure", ""},
	{"Notification", "permission_prompt|elicitation_dialog|elicitation_url_dialog|agent_needs_input"},
}

var errSettings = errors.New("The settings file of Claude Code could not be read, so nothing was changed")

// SettingsFile is where Claude Code keeps the settings for all projects.
func SettingsFile() (string, error) {
	if dir := os.Getenv("CLAUDE_CONFIG_DIR"); dir != "" {
		return filepath.Join(dir, "settings.json"), nil
	}
	home, err := os.UserHomeDir()
	return filepath.Join(home, ".claude", "settings.json"), err
}

// Installed says whether Claude Code is on this computer.
func (h Hooks) Installed() bool {
	_, err := os.Stat(filepath.Dir(h.File))
	return err == nil
}

type hook struct {
	Type    string   `json:"type"`
	Command string   `json:"command"`
	Args    []string `json:"args"`
	Timeout int      `json:"timeout,omitempty"`
}

// ours is true for a hook that starts Phone Deck, also one from another folder.
func (k hook) ours() bool {
	name := strings.ToLower(filepath.Base(strings.ReplaceAll(k.Command, `\`, "/")))
	return strings.TrimSuffix(name, ".exe") == "phonedeck" && len(k.Args) > 0 && k.Args[len(k.Args)-1] == "claude"
}

// On says whether Claude Code starts this very program for every event.
func (h Hooks) On() bool {
	_, hooks, err := h.read()
	if err != nil {
		return false
	}
	for _, e := range events {
		found := false
		for _, g := range groups(hooks.get(e.name)) {
			for _, k := range parse(g) {
				found = found || k.ours() && k.Command == h.Exe && slices.Equal(k.Args, h.Args)
			}
		}
		if !found {
			return false
		}
	}
	return true
}

// Set adds or removes the hooks.
func (h Hooks) Set(on bool) error {
	all, hooks, err := h.read()
	if err != nil {
		return err
	}
	for i := 0; i < len(hooks); i++ {
		list := groups(hooks[i].raw)
		if list == nil {
			continue
		}
		kept := slices.DeleteFunc(slices.Clone(list), func(g json.RawMessage) bool {
			ks := parse(g)
			return len(ks) > 0 && !slices.ContainsFunc(ks, func(k hook) bool { return !k.ours() })
		})
		if len(kept) == len(list) {
			continue
		}
		if len(kept) == 0 {
			hooks = slices.Delete(hooks, i, i+1)
			i--
			continue
		}
		hooks[i].raw = must(kept)
	}
	if on {
		for _, e := range events {
			g := struct {
				Matcher string `json:"matcher,omitempty"`
				Hooks   []hook `json:"hooks"`
			}{e.matcher, []hook{{"command", h.Exe, h.Args, 10}}}
			hooks.set(e.name, must(append(groups(hooks.get(e.name)), must(g))))
		}
	}
	if len(hooks) == 0 {
		all = slices.DeleteFunc(all, func(f field) bool { return f.key == "hooks" })
	} else {
		all.set("hooks", hooks.json())
	}
	return h.write(all)
}

func (h Hooks) read() (all, hooks object, err error) {
	b, err := os.ReadFile(h.File)
	if errors.Is(err, fs.ErrNotExist) {
		return nil, nil, nil
	}
	if err != nil {
		return nil, nil, errSettings
	}
	if len(bytes.TrimSpace(b)) == 0 {
		return nil, nil, nil
	}
	if all, err = parseObject(b); err != nil {
		return nil, nil, errSettings
	}
	raw := all.get("hooks")
	if raw == nil {
		return all, nil, nil
	}
	if hooks, err = parseObject(raw); err != nil {
		return nil, nil, errSettings
	}
	// A list we cannot read is never written over.
	for _, e := range events {
		if raw := hooks.get(e.name); raw != nil && groups(raw) == nil {
			return nil, nil, errSettings
		}
	}
	return all, hooks, nil
}

func (h Hooks) write(all object) error {
	was, err := os.ReadFile(h.File)
	if err == nil {
		if err := os.WriteFile(h.Backup, was, 0o600); err != nil {
			return err
		}
	} else if !errors.Is(err, fs.ErrNotExist) {
		return err
	}
	var out bytes.Buffer
	if err := json.Indent(&out, all.json(), "", "  "); err != nil {
		return err
	}
	out.WriteByte('\n')
	// The file may be a link to one kept elsewhere, which a rename would replace.
	target := h.File
	if real, err := filepath.EvalSymlinks(target); err == nil {
		target = real
	}
	tmp := target + ".phonedeck"
	if err := os.WriteFile(tmp, out.Bytes(), 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, target)
}

func groups(raw json.RawMessage) []json.RawMessage {
	var list []json.RawMessage
	json.Unmarshal(raw, &list)
	return list
}

func parse(group json.RawMessage) []hook {
	var g struct{ Hooks []hook }
	if json.Unmarshal(group, &g) != nil {
		return nil // not ours, so it stays as it is
	}
	return g.Hooks
}

// object is a JSON object that keeps its order.
type object []field

type field struct {
	key string
	raw json.RawMessage
}

func parseObject(b []byte) (object, error) {
	d := json.NewDecoder(bytes.NewReader(bytes.TrimPrefix(b, []byte("\xef\xbb\xbf"))))
	if t, err := d.Token(); err != nil || t != json.Delim('{') {
		return nil, errors.New("not an object")
	}
	var o object
	for d.More() {
		k, err := d.Token()
		if err != nil {
			return nil, err
		}
		var raw json.RawMessage
		if err := d.Decode(&raw); err != nil {
			return nil, err
		}
		o = append(o, field{k.(string), raw})
	}
	_, err := d.Token() // the closing bracket
	return o, err
}

func (o object) get(key string) json.RawMessage {
	for _, f := range o {
		if f.key == key {
			return f.raw
		}
	}
	return nil
}

func (o *object) set(key string, raw json.RawMessage) {
	for i := range *o {
		if (*o)[i].key == key {
			(*o)[i].raw = raw
			return
		}
	}
	*o = append(*o, field{key, raw})
}

func (o object) json() json.RawMessage {
	var b bytes.Buffer
	b.WriteByte('{')
	for i, f := range o {
		if i > 0 {
			b.WriteByte(',')
		}
		b.Write(must(f.key))
		b.WriteByte(':')
		b.Write(f.raw)
	}
	b.WriteByte('}')
	return b.Bytes()
}

// must encodes without changing <, > and & in other people's commands.
func must(v any) json.RawMessage {
	var b bytes.Buffer
	enc := json.NewEncoder(&b)
	enc.SetEscapeHTML(false)
	if err := enc.Encode(v); err != nil {
		panic(err) // only strings and valid JSON come here
	}
	return bytes.TrimSpace(b.Bytes())
}
