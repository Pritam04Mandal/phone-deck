//go:build !windows

package platform

import (
	"errors"
	"image"
	"os"
	"path/filepath"
)

var errNoScreenshot = errors.New("Screenshots are not ready on " + OSName + " yet")

func ScreenshotFolder() (string, error) {
	home, err := os.UserHomeDir()
	return filepath.Join(home, "Pictures", "Screenshots"), err
}

func Screenshot(string) (*image.NRGBA, error) { return nil, errNoScreenshot }
func CopyImage(*image.NRGBA, []byte) error    { return errNoScreenshot }
