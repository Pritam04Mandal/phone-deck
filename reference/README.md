# Go draft

An early experiment, written before the final plan. Use it for ideas and per-system code, not as a base to extend blindly.

**Useful:** `sys_linux.go`, `sys_darwin.go`, `sys_windows.go`, `keys.go` (key codes for all three systems), `qr.go` (QR encoder with no dependencies), `status.go`, and the tests.

**Differs from the plan**

- Plain HTTP with polling. The plan is TLS and WebSocket.
- One shared token for every phone. The plan is one key per phone.
- The phone screen is a web page. The plan is a Flutter app.
- No USB mode, desktop window, activity log or Colour blocks theme.

**Tested:** Go tests pass. `go vet` passes for Linux, Windows and Mac. On Linux in a container with stand-in tools for `podman`, `wpctl` and `playerctl`, a phone-sized browser could pair from the QR code, run commands, use the second tap, change volume and mic, and switch between two computers.

**Never tested:** real hotkeys on any system, opening apps, anything on Windows or Mac, and a real phone.

Run: `cd go-draft`, then `go run .` (Go 1.24). `sys_windows.go` compiles but has never run on a real Windows PC.
