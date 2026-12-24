# Phone Deck

An Android phone as a button panel for your computer. So far: every button type, both themes and
live tiles, over USB, on Windows, with a window and a tray icon on the computer.

## Use it

Build it once (see "Build and test"), then start it in PowerShell from this folder:

```powershell
.\app\build\windows\x64\runner\Release\phone_deck.exe
```

The window starts the service by itself. Plug in the phone, open **Phones** and choose **Pair**. Closing the window
leaves the service and the tray icon running. **Quit** in the tray menu stops both. To stop everything when the
window closes, turn off "Keep running when I close the window" in Settings.

**Start when I log in** in Settings makes Windows start Phone Deck when you sign in, in the tray without the window. It
adds a "Phone Deck" entry for this copy of the app to the startup list of your account, the same one Task Manager
shows under Startup apps. Turn it on again after moving Phone Deck to another folder.

The service also works without the window:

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

Settings are in `%APPDATA%\phonedeck`. Change buttons in the window, or edit `config.json` there. The phone shows the change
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
| Take a screenshot | `"screenshot": "screen"` (the screen in use), or `all`, `window` |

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

## Screenshots

A screenshot button saves a PNG and copies the picture, so it can be pasted straight away. The folder is in the
window under Settings > Screenshots, and starts as the one Windows uses (Pictures > Screenshots). In `config.json` it
is `screenshots`. A button that presses a hotkey such as `win+alt+printscreen` leaves the folder to Windows. Settings
shows how many there are and can change them all. A game that takes over the whole screen may come out black. Borderless
mode solves that.

## Pages

**Hide on phone** keeps a page on the computer but takes it off the phone. Its buttons cannot be pressed then. **Delete
page** removes it. Both work for every page, as long as one stays on the phone.

## Podman or Docker

Settings > Containers chooses which one the live tile and new pages use. **Automatic** takes the one that answers, Podman
first. A page with container buttons has a bar below them, to change Podman or Docker and the name of the container for
the whole page at once.

## Popups from Claude Code

Settings > Claude Code turns them on. The phone then shows a popup when Claude Code finishes, stops with an error or
waits for an answer, in the terminal and in the Code tab of the Claude app. Phone Deck has to be open on the phone.
Normal chats in the Claude app are not covered.

It adds [hooks](https://code.claude.com/docs/en/hooks) to `%USERPROFILE%\.claude\settings.json` that start
`phonedeck.exe claude`, and leaves the rest of that file alone. The version from before is kept as
`claude-settings.before.json` in the settings folder. Turning it off removes the hooks. After moving Phone Deck to
another folder, turn it on again.

## Build and test

Load the tools first with `. .\tools\env.ps1`.

```powershell
go -C service test ./...
go -C service build -o ..\build\phonedeck.exe .
```

Quit Phone Deck from the tray (or stop the service with Ctrl+C) before building, because Windows locks the files.

From the `app` folder:

```powershell
flutter test
flutter test --update-goldens   # only after a wanted change to how a screen looks
flutter build windows --release
flutter build apk --debug
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

The window finds `build\phonedeck.exe` and `tools\platform-tools\adb.exe` in the folders above it. `--config <folder>`
makes it use another settings folder, which is useful for trying things out.

Flutter prints a warning about `flutter_secure_storage_windows` on every command. It can be ignored: only the phone
uses that package, and its Windows part would need Developer Mode, so `packages/no_secure_storage_windows` stands in.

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
| `service/internal/claude` | Popups from Claude Code, and its hooks |
| `service/internal/platform` | Everything that differs between Windows, Mac and Linux |
| `service/internal/control` | How `pair`, `phones` and `remove` reach the running service |
| `app/` | The Flutter app: the Android app, and the window on the computer |
| `app/lib/src/desktop` | The window and the tray menu. `host_windows.dart` is the only part special to Windows. |
| `app/windows/runner` | The Windows side: tray icon, title bar, one window at a time, starting at sign-in |
| `packages/no_secure_storage_windows` | An empty stand-in, see above |
| `packages/deck_ui/` | Themes, fonts, icons, keys and motion, shared by the phone and the window |
| `packages/deck_ui/lib/src/motion.dart` | Every speed, size and curve that moves |
| `app/test/goldens/` | Pictures of every screen in every theme |
