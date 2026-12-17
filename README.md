# Phone Deck

An Android phone as a button panel for your computer. So far: one button, over USB, on Windows.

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

Settings are in `%APPDATA%\phonedeck`. Edit `config.json` there to change buttons. Reopen the app to see new
names, icons and colours. Actions change straight away.

## Build and test

Load the tools first with `. .\tools\env.ps1`.

```powershell
go -C service test ./...
go -C service build -o ..\build\phonedeck.exe .
```

From the `app` folder:

```powershell
flutter test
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
| `service/internal/platform` | Everything that differs between Windows, Mac and Linux |
| `service/internal/control` | How `pair`, `phones` and `remove` reach the running service |
| `app/` | The Flutter Android app |
| `packages/deck_ui/` | Colours, font, icons and keys, to be shared with the desktop app |
