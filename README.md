# Phone Deck

An Android phone as a button panel for your computer. So far: every button type, both themes and
live tiles, over USB, on Windows.

## Use it

Run these in PowerShell from this folder.

```powershell
. .\tools\env.ps1
.\build\phonedeck.exe
```

Leave that window open. In a second window:

```powershell
.\build\phonedeck.exe pair
.\build\phonedeck.exe phones
.\build\phonedeck.exe remove CPH2381
```

Settings are in `%APPDATA%\phonedeck`. Edit `config.json` there to change buttons. The phone shows the change
within a few seconds.

`.\build\phonedeck.exe template gaming` adds two pages for gaming after your own: **Gaming** (mute microphone, save
clip, record, screenshot, Game Bar, mute sound) and **Games** (Steam, Epic Games, Xbox, Discord and more). Saving a
clip only works if background recording is on in Windows Settings > Gaming > Captures.

`.\build\phonedeck.exe reset-buttons` goes back to the starter buttons and keeps a dated copy of yours.

To move a button, hold it on the phone and drag. The new order is saved in `config.json`.

Themes, light and dark, vibration and keeping the screen on are in the phone's Settings.

## Live tiles

CPU, memory, containers, volume, microphone and the current song. The computer only measures while a phone shows
them. Turn them off with "Show live tiles" in the phone's Settings.

- Containers come from Podman or Docker. The tile says "Not available" when neither is running. Nothing is started.
- The microphone tile mutes every microphone, because an app can use one that is not the Windows default. Turning
  it on again leaves alone any that were muted before.
- The song comes from the Windows media controls, so any app that shows up there works.

## Activity

Every press is written to `activity.jsonl` in the settings folder, with its result and output. Entries are removed
after 7 days. Moving the volume is not written down.

```powershell
.\build\phonedeck.exe activity
.\build\phonedeck.exe activity 100
```

## Buttons

A page holds up to six buttons. Each button has one action:

| Action | Example |
|---|---|
| Open an app | `"open": ["notepad.exe"]` |
| Open a website | `"url": "https://example.com"` |
| Press a hotkey | `"hotkey": "ctrl+shift+s"` |
| Run a command | `"run": ["git", "pull"], "dir": "C:\\code\\my-project"` |
| Media | `"media": "playpause"`, or `next`, `previous`, `volumeup`, `volumedown`, `mute`, `micmute` |

```json
{
  "id": "pull", "label": "Git pull", "icon": "git", "color": "pink", "confirm": true,
  "action": { "run": ["git", "pull"], "dir": "~/code/my-project" },
  "windows": { "run": ["git", "pull"], "dir": "C:\\code\\my-project" }
}
```

- `id` must be different for every button.
- `confirm` makes the button need a second tap within 4 seconds.
- `windows`, `mac` and `linux` replace `action` on that system. Without `action`, the button only shows on the
  systems you list.
- `run` takes a program and its arguments, not one line of shell. It stops after 2 minutes.
- `mod` in a hotkey means Cmd on a Mac and Ctrl elsewhere.
- Hotkeys and media keys work on Windows only so far. Windows ignores them while an app that runs as
  administrator is in front.

## Build and test

Load the tools first with `. .\tools\env.ps1`.

```powershell
go -C service test ./...
go -C service build -o ..\build\phonedeck.exe .
```

Stop the running service with Ctrl+C before building, because Windows locks the file.

From the `app` folder:

```powershell
flutter test
flutter test --update-goldens   # only after a wanted change to how a screen looks
flutter build apk --debug
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

## Layout

| Folder | What it holds |
|---|---|
| `service/` | The Go program on the computer. `main.go` has the commands. |
| `service/internal/server` | Encrypted connection and messages |
| `service/internal/usb` | Finds phones through adb |
| `service/internal/pairing`, `phones`, `identity` | One-time codes, hashed keys, certificate |
| `service/internal/config`, `runner` | Buttons, and running what they do |
| `service/internal/live` | Reads what the live tiles show |
| `service/internal/activity` | The record of presses |
| `service/internal/platform` | Everything that differs between Windows, Mac and Linux |
| `service/internal/control` | How `pair`, `phones` and `remove` reach the running service |
| `app/` | The Flutter Android app |
| `packages/deck_ui/` | Themes, fonts, icons, keys and motion, to be shared with the desktop app |
| `packages/deck_ui/lib/src/motion.dart` | Every speed, size and curve that moves |
| `app/test/goldens/` | Pictures of every screen in every theme |
