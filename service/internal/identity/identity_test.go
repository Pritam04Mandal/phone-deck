package identity

import "testing"

func TestIdentityIsKept(t *testing.T) {
	dir := t.TempDir()
	a, err := Load(dir)
	if err != nil {
		t.Fatal(err)
	}
	b, err := Load(dir)
	if err != nil {
		t.Fatal(err)
	}
	if Fingerprint(a) != Fingerprint(b) || len(Fingerprint(a)) != 64 {
		t.Error("the fingerprint changed after a restart")
	}
}
