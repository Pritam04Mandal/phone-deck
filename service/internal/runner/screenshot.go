package runner

import (
	"bytes"
	"errors"
	"fmt"
	"image/png"
	"os"
	"path/filepath"
	"time"

	"phonedeck/service/internal/platform"
)

// screenshot saves the picture as a file and puts it on the clipboard.
func screenshot(what, dir string) (Result, error) {
	img, err := platform.Screenshot(what)
	if err != nil {
		return Result{}, err
	}
	var b bytes.Buffer
	fast := png.Encoder{CompressionLevel: png.BestSpeed}
	if err := fast.Encode(&b, img); err != nil {
		return Result{}, err
	}
	copied := platform.CopyImage(img, b.Bytes())
	path, err := keep(dir, time.Now(), b.Bytes())
	if err != nil {
		if copied == nil {
			return Result{Output: err.Error()}, errors.New("Copied, but it could not be saved in the screenshot folder")
		}
		return Result{Output: err.Error()}, errors.New("The screenshot could not be saved")
	}
	r := Result{Line: "Saved and copied", Output: path}
	if copied != nil {
		r.Line = "Saved, but not copied"
	}
	return r, nil
}

// keep writes the file without ever replacing another one.
func keep(dir string, now time.Time, b []byte) (string, error) {
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return "", err
	}
	name := "Screenshot " + now.Format("2006-01-02 150405")
	for n := 1; ; n++ {
		path := filepath.Join(dir, name+".png")
		if n > 1 {
			path = filepath.Join(dir, fmt.Sprintf("%s (%d).png", name, n))
		}
		f, err := os.OpenFile(path, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0o644)
		if errors.Is(err, os.ErrExist) && n < 100 {
			continue
		}
		if err != nil {
			return "", err
		}
		_, err = f.Write(b)
		return path, errors.Join(err, f.Close())
	}
}
