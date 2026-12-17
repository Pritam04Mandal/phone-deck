// Phone Deck: turns a phone into a button deck for this computer.
package main

import (
	"crypto/rand"
	"embed"
	"encoding/hex"
	"errors"
	"flag"
	"fmt"
	"io/fs"
	"log"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

//go:embed web
var webFiles embed.FS

func main() {
	addr := flag.String("listen", ":7878", "address to listen on, for example 100.64.0.5:7878 for Tailscale only")
	dir := flag.String("config", "", "folder holding config.json and token (default: your user config folder)")
	newToken := flag.Bool("new-token", false, "replace the pairing token, which unpairs every phone")
	flag.Parse()
	log.SetFlags(log.Ltime)

	if *dir == "" {
		base, err := os.UserConfigDir()
		if err != nil {
			log.Fatal(err)
		}
		*dir = filepath.Join(base, "phonedeck")
	}
	if err := os.MkdirAll(*dir, 0o700); err != nil {
		log.Fatal(err)
	}
	token, err := loadToken(filepath.Join(*dir, "token"), *newToken)
	if err != nil {
		log.Fatal(err)
	}
	cfgPath := filepath.Join(*dir, "config.json")
	if _, err := os.Stat(cfgPath); errors.Is(err, fs.ErrNotExist) {
		if err := os.WriteFile(cfgPath, []byte(defaultConfig), 0o600); err != nil {
			log.Fatal(err)
		}
	}
	if _, err := loadConfig(cfgPath); err != nil {
		log.Printf("config.json has a problem: %v", err)
	}

	ln, err := net.Listen("tcp", *addr)
	if err != nil {
		log.Fatalf("cannot listen on %s: %v (is Phone Deck already running?)", *addr, err)
	}
	printPairing(ln.Addr().(*net.TCPAddr), token, cfgPath)

	web, _ := fs.Sub(webFiles, "web")
	s := &server{token: token, cfgPath: cfgPath, web: web, stats: &collector{}}
	srv := &http.Server{Handler: s.routes(), ReadHeaderTimeout: 5 * time.Second, MaxHeaderBytes: 16 << 10}
	log.Fatal(srv.Serve(ln))
}

func loadToken(path string, fresh bool) (string, error) {
	if !fresh {
		if b, err := os.ReadFile(path); err == nil && len(strings.TrimSpace(string(b))) >= 32 {
			return strings.TrimSpace(string(b)), nil
		}
	}
	raw := make([]byte, 16)
	if _, err := rand.Read(raw); err != nil {
		return "", err
	}
	t := hex.EncodeToString(raw)
	return t, os.WriteFile(path, []byte(t+"\n"), 0o600)
}

// addresses lists the IPv4 addresses a phone could use, likeliest first.
func addresses(bound net.IP) []string {
	if bound != nil && !bound.IsUnspecified() {
		return []string{bound.String()}
	}
	var out []string
	seen := map[string]bool{}
	add := func(ip net.IP) {
		if ip4 := ip.To4(); ip4 != nil && !ip4.IsLoopback() && !ip4.IsLinkLocalUnicast() && !seen[ip4.String()] {
			seen[ip4.String()] = true
			out = append(out, ip4.String())
		}
	}
	// No packet is sent: this only asks the system which address it would use.
	if c, err := net.Dial("udp4", "192.0.2.1:9"); err == nil {
		add(c.LocalAddr().(*net.UDPAddr).IP)
		c.Close()
	}
	list, _ := net.InterfaceAddrs()
	for _, a := range list {
		if n, ok := a.(*net.IPNet); ok {
			add(n.IP)
		}
	}
	if len(out) == 0 {
		out = []string{"127.0.0.1"}
	}
	return out
}

func printPairing(a *net.TCPAddr, token, cfgPath string) {
	prepareConsole()
	link := func(ip string) string {
		return fmt.Sprintf("http://%s/#t=%s", net.JoinHostPort(ip, fmt.Sprint(a.Port)), token)
	}
	ips := addresses(a.IP)
	fmt.Printf("\nPhone Deck on %s/%s\n\nScan with your phone's camera:\n\n", runtime.GOOS, runtime.GOARCH)
	if c, err := encodeQR(link(ips[0])); err == nil {
		fmt.Print(c.text())
	}
	fmt.Println("\nOr open one of these links on the phone:")
	for _, ip := range ips {
		fmt.Println("  " + link(ip))
	}
	fmt.Printf("\nAnyone with this link can press your buttons, so keep it private.\nButtons: %s\nStop with Ctrl+C.\n\n", cfgPath)
}
