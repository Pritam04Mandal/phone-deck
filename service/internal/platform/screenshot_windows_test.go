package platform

import (
	"bytes"
	"image/png"
	"os"
	"path/filepath"
	"testing"
)

// This looks at the real screen, and keeps nothing.
func TestScreenshot(t *testing.T) {
	for what := range Screenshots {
		img, err := Screenshot(what)
		if err != nil {
			t.Log(what, err) // nobody is signed in, or the computer is locked
			continue
		}
		colours := map[[3]byte]bool{}
		for i := 0; i+3 < len(img.Pix); i += 4 * 97 {
			colours[[3]byte(img.Pix[i:i+3])] = true
		}
		t.Log(what, img.Rect.Size(), len(colours), "colours")
		if len(colours) < 2 {
			t.Log("one colour only")
		}
	}
	if f, err := ScreenshotFolder(); err != nil || !filepath.IsAbs(f) {
		t.Error(f, err)
	}
}

// Replaces what is on the clipboard, so it only runs when asked to.
func TestCopyImage(t *testing.T) {
	if os.Getenv("PHONEDECK_CLIPBOARD") == "" {
		t.Skip("set PHONEDECK_CLIPBOARD=1 to run it")
	}
	img := opaque(bytes.Repeat([]byte{30, 20, 10, 0, 60, 50, 40, 0}, 6), 4, 3)
	var b bytes.Buffer
	png.Encode(&b, img)
	if err := CopyImage(img, b.Bytes()); err != nil {
		t.Fatal(err)
	}
}
