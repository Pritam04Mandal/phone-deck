package usb

import (
	"strings"
	"testing"
)

func TestReadList(t *testing.T) {
	body := "0a1b2c3d               device product:OP535DL1 model:CPH2381 device:OP535DL1 transport_id:1\n" +
		"emulator-5554\tunauthorized transport_id:2\n"
	r := strings.NewReader("0000" + "0086" + body + "zzzz")
	if l, err := readList(r); err != nil || len(l) != 0 {
		t.Fatal(l, err)
	}
	if len(body) != 0x86 {
		t.Fatalf("test body is %x long", len(body))
	}
	l, err := readList(r)
	if err != nil || len(l) != 2 {
		t.Fatal(l, err)
	}
	if l[0] != (Device{"0a1b2c3d", "device", "CPH2381"}) || l[1].State != "unauthorized" {
		t.Errorf("%+v", l)
	}
	if _, err := readList(r); err == nil {
		t.Error("accepted nonsense")
	}
}

func TestPick(t *testing.T) {
	w := &Watcher{}
	if _, err := w.Pick(""); err == nil {
		t.Error("picked a phone from none")
	}
	w.devices = map[string]Device{"a": {Serial: "a", State: "device"}, "b": {Serial: "b", State: "unauthorized"}}
	if d, err := w.Pick(""); err != nil || d.Serial != "a" {
		t.Error(d, err)
	}
	if _, err := w.Pick("b"); err == nil || !strings.Contains(err.Error(), "Allow") {
		t.Error(err)
	}
	w.devices["c"] = Device{Serial: "c", State: "device"}
	if _, err := w.Pick(""); err == nil {
		t.Error("guessed between two phones")
	}
}
