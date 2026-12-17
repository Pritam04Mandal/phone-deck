package platform

import "image"

// Screenshots. Each system provides these in its own screenshot file:
//
//	ScreenshotFolder()   where this system usually keeps them
//	Screenshot(what)     take one
//	CopyImage(img, png)  put it on the clipboard

// Screenshots are the things Screenshot can take a picture of.
var Screenshots = set("screen", "all", "window")

// opaque changes the pixels Windows gives (blue, green, red, unused) to an image.
func opaque(bgrx []byte, w, h int) *image.NRGBA {
	img := image.NewNRGBA(image.Rect(0, 0, w, h))
	for i := 0; i+3 < len(img.Pix); i += 4 {
		img.Pix[i], img.Pix[i+1], img.Pix[i+2], img.Pix[i+3] = bgrx[i+2], bgrx[i+1], bgrx[i], 255
	}
	return img
}
