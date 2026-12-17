// Package claude connects Claude Code to the phone. Claude Code runs a program of our choice when it finishes or
// needs an answer, which it calls a hook. See https://code.claude.com/docs/en/hooks.
package claude

import (
	"encoding/json"
	"errors"
	"io"
	"path/filepath"
	"regexp"
	"strings"
)

// News is what the phone shows.
type News struct {
	Kind  string `json:"kind"` // done, ask or failed
	Title string `json:"title"`
	Line  string `json:"line"`
}

const (
	maxInput = 8 << 20
	maxLine  = 240 // characters. The popup is small
)

// Read turns what Claude Code gives a hook into news. ok is false when it is nothing for the phone.
func Read(r io.Reader) (n News, ok bool, err error) {
	var in struct {
		Event   string `json:"hook_event_name"`
		Folder  string `json:"cwd"`
		Last    string `json:"last_assistant_message"`
		Message string `json:"message"`
	}
	if err := json.NewDecoder(io.LimitReader(r, maxInput)).Decode(&in); err != nil {
		return n, false, errors.New("this is meant to be started by Claude Code")
	}
	where := ""
	if name := filepath.Base(filepath.Clean(strings.ReplaceAll(in.Folder, `\`, "/"))); in.Folder != "" && name != "." && name != "/" {
		where = " in " + name
	}
	switch in.Event {
	case "Stop":
		return News{"done", "Claude finished" + where, plain(in.Last)}, true, nil
	case "StopFailure":
		return News{"failed", "Claude stopped" + where, "Something went wrong. Look at the computer"}, true, nil
	case "Notification":
		return News{"ask", "Claude needs you" + where, plain(in.Message)}, true, nil
	}
	return n, false, nil
}

var marks = regexp.MustCompile("^(#+|[-*>]|\\d+\\.)\\s+|\\*\\*|`|\\]\\([^)]*\\)")

// plain gives the first line with words in it, without Markdown.
func plain(s string) string {
	for line := range strings.Lines(s) {
		line = strings.TrimSpace(line)
		if strings.HasPrefix(line, "```") {
			continue
		}
		// A link keeps its text.
		if strings.Contains(line, "](") {
			line = strings.ReplaceAll(line, "[", "")
		}
		line = strings.TrimSpace(marks.ReplaceAllString(line, ""))
		if line == "" || strings.Trim(line, "-=|* ") == "" {
			continue
		}
		if r := []rune(line); len(r) > maxLine {
			return strings.TrimSpace(string(r[:maxLine-1])) + "…"
		}
		return line
	}
	return ""
}
