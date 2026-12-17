package main

import (
	"errors"
	"strings"
)

// A small QR encoder: always version 5, error correction L, which holds 106 bytes.
const qrSize = 37

type qrCode [qrSize][qrSize]bool

func (q *qrCode) black(x, y int) bool {
	return x >= 0 && y >= 0 && x < qrSize && y < qrSize && q[y][x]
}

func encodeQR(s string) (*qrCode, error) {
	const dataLen, ecLen = 108, 26
	if len(s) > 106 {
		return nil, errors.New("link too long for the QR code")
	}
	// Byte mode (0100), an 8-bit length, the text, then padding.
	bits := []bool{false, true, false, false}
	put := func(b byte) {
		for i := 7; i >= 0; i-- {
			bits = append(bits, b>>i&1 == 1)
		}
	}
	put(byte(len(s)))
	for i := 0; i < len(s); i++ {
		put(s[i])
	}
	for i := 0; i < 4 || len(bits)%8 != 0; i++ {
		bits = append(bits, false)
	}
	for p := byte(0xEC); len(bits) < dataLen*8; p ^= 0xEC ^ 0x11 {
		put(p)
	}
	bits = bits[:dataLen*8]

	// Reed-Solomon error correction over GF(256).
	mul := func(a, b byte) (r byte) {
		for ; b > 0; b >>= 1 {
			if b&1 == 1 {
				r ^= a
			}
			hi := a & 0x80
			a <<= 1
			if hi != 0 {
				a ^= 0x1D
			}
		}
		return
	}
	gen := make([]byte, ecLen) // monic generator, leading 1 left out
	gen[ecLen-1] = 1
	root := byte(1)
	for i := 0; i < ecLen; i++ {
		for j := range gen {
			gen[j] = mul(gen[j], root)
			if j+1 < ecLen {
				gen[j] ^= gen[j+1]
			}
		}
		root = mul(root, 2)
	}
	ec := make([]byte, ecLen)
	for i := 0; i < dataLen; i++ {
		var b byte
		for j := 0; j < 8; j++ {
			b <<= 1
			if bits[i*8+j] {
				b |= 1
			}
		}
		f := b ^ ec[0]
		ec = append(ec[1:], 0)
		for j := range ec {
			ec[j] ^= mul(gen[j], f)
		}
	}
	for _, b := range ec {
		put(b)
	}

	var q, fixed qrCode
	set := func(x, y int, v bool) {
		if x >= 0 && y >= 0 && x < qrSize && y < qrSize {
			q[y][x], fixed[y][x] = v, true
		}
	}
	for i := 0; i < qrSize; i++ {
		set(i, 6, i%2 == 0)
		set(6, i, i%2 == 0)
	}
	square := func(cx, cy, r int, white func(d int) bool) {
		for dy := -r; dy <= r; dy++ {
			for dx := -r; dx <= r; dx++ {
				set(cx+dx, cy+dy, !white(max(dx, -dx, dy, -dy)))
			}
		}
	}
	for _, c := range [][2]int{{3, 3}, {qrSize - 4, 3}, {3, qrSize - 4}} {
		square(c[0], c[1], 4, func(d int) bool { return d == 2 || d == 4 })
	}
	square(30, 30, 2, func(d int) bool { return d == 1 })
	const format = 0x77C4 // level L, mask 0
	for i := 0; i < 15; i++ {
		v := format>>i&1 == 1
		switch { // beside the top left square
		case i < 6:
			set(8, i, v)
		case i < 8:
			set(8, i+1, v)
		case i == 8:
			set(7, 8, v)
		default:
			set(14-i, 8, v)
		}
		if i < 8 { // and split over the other two
			set(qrSize-1-i, 8, v)
		} else {
			set(8, qrSize-15+i, v)
		}
	}
	set(8, qrSize-8, true)

	n, up := 0, true
	for right := qrSize - 1; right > 0; right -= 2 {
		if right == 6 {
			right--
		}
		for i := 0; i < qrSize; i++ {
			y := i
			if up {
				y = qrSize - 1 - i
			}
			for _, x := range []int{right, right - 1} {
				if !fixed[y][x] {
					v := n < len(bits) && bits[n]
					n++
					q[y][x] = v != ((x+y)%2 == 0)
				}
			}
		}
		up = !up
	}
	return &q, nil
}

// text draws two rows per line, black on white whatever the terminal theme.
func (q *qrCode) text() string {
	var b strings.Builder
	const quiet = 2
	for y := -quiet; y < qrSize+quiet; y += 2 {
		b.WriteString("  \x1b[30;107m")
		for x := -quiet; x < qrSize+quiet; x++ {
			switch top, bot := q.black(x, y), q.black(x, y+1); {
			case top && bot:
				b.WriteString("█")
			case top:
				b.WriteString("▀")
			case bot:
				b.WriteString("▄")
			default:
				b.WriteString(" ")
			}
		}
		b.WriteString("\x1b[0m\n")
	}
	return b.String()
}
