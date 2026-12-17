# Technical plan (proposed)

| Part | Choice | Why |
|---|---|---|
| Android app | Flutter | Pritam knows it. Covers scanning, keep-awake and vibration. |
| Computer service | Go | One static file per system, runs without a window, works on musl |
| Desktop window and tray | Flutter desktop | Shares theme code with the phone, so the editor preview matches |
| Storage | Files | No database |

Suggested layout:

```
service/            Go service
app/                Flutter: Android app and desktop window
packages/deck_ui/   Themes, keys, tiles and motion shared by both
```

## Connection

The details below are a starting proposal. Review them before phase 1.

- One protocol for both modes: a WebSocket over TLS. JSON messages with a `type` and a protocol version.
- On first run the service creates a self-signed certificate and keeps it.
- **QR contents:** a `phonedeck://pair` link with the computer's addresses, port, certificate fingerprint (SHA-256) and a one-time pairing code.
- The pairing code works once and expires after a few minutes. A successful pairing gives that phone its own random key.
- The service stores only a hash of each phone's key. The phone keeps its key in Android secure storage.
- The phone refuses a certificate whose fingerprint differs from the paired one.
- **USB:** the service runs `adb reverse` for its port when a device appears. The phone then connects to its own localhost with the same TLS and key.
- Wi-Fi can be switched off, in which case the service listens on localhost only.
- The desktop window talks to the service over a separate local channel (Unix socket or Windows named pipe) that phones cannot reach. Only this channel can change buttons, phones or settings.

Messages from the phone: `press` (id, confirmed), `reorder` (page, ids), `volume`, `mic`, `media`.
Messages from the service: `deck` (names, icons, colours, never commands), `status`, `result` (id, ok, last line, output).

## Files on the computer

In the user's config folder, readable only by that user:

- `config.json`: name, settings, pages and buttons. Safe to copy to another computer.
- `phones.json`: paired phones and hashed keys
- `identity/`: certificate and private key
- `activity.jsonl`: one line per press, entries older than 7 days removed

## Per system

| | Linux | Mac | Windows |
|---|---|---|---|
| Hotkeys | `/dev/uinput` virtual keyboard | `CGEvent`, or System Events as the draft does | `SendInput` |
| Volume and mic | `wpctl`, then `pactl` | `osascript` | Core Audio, phase 6 |
| Song | `playerctl` | Spotify or Music by AppleScript | Media session API, phase 6 |
| Start at login | XDG autostart or systemd user unit | LaunchAgent | Run key or startup task |

Linux rule: `KERNEL=="uinput", TAG+="uaccess", OPTIONS+="static_node=uinput"`.
Keep its filename below `73-` so `uaccess` applies. Systems without systemd-logind or elogind need a group rule instead.

## Build order

**Windows first.** Stop after each phase for Pritam to test.

1. **Pair over Wi-Fi, one working button, on Windows.** Service and Android app.
   Done when a real phone scans the code, presses a button that runs a command on the Windows PC, reconnects after a restart, and a removed phone is refused. Includes the Windows Firewall prompt: private networks only.
2. **All button types on Windows**, including the second tap and the command result screen.
3. **Both themes** with System, Light and Dark, plus the motion in `design.md`.
4. **USB mode** on Windows and automatic switching.
5. **Desktop window and tray on Windows:** button editor, templates, phones, settings.
6. **Live tiles and activity on Windows.** CPU, memory and containers first, then volume, mic and song.
7. **Windows installer** and start at login.
8. **Mac and Linux:** hotkeys, permissions, volume, mic, song, tray and packages. Test on the MacBook and archbox.

## Windows notes

- **Tools:** Git, Go, Flutter, and Android Studio for the Android SDK and `adb`. Phase 5 also needs Visual Studio with the "Desktop development with C++" workload, which Flutter uses to build Windows apps. Run `flutter doctor` to check.
- **Hotkeys:** `SendInput` with virtual key codes. Windows blocks input into apps running as administrator.
- **Opening apps:** try `PATH`, then `ShellExecute`. Some tools, such as VS Code's `code`, are `.cmd` files.
- **Commands:** run the program with its arguments and hide the console window.
- **Containers:** Podman and Docker on Windows run in a virtual machine that may be stopped. Show "Not available" rather than an error.
- **Volume and mic:** Core Audio (`IAudioEndpointVolume`). **Song:** the system media session API. Both need research before choosing a library.
- **USB:** some phones need a driver from their maker.
- **Unsigned app:** SmartScreen will warn when the app is copied to another PC.

## Open questions for Pritam

1. Is Go approved for the service, or does he prefer Node.js?
2. Which Android version is the test phone on?
3. Is the speed and bounce of the motion prototypes right?
