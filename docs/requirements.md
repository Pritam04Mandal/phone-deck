# Requirements, version 1

All three systems are in version 1. **Windows is built and tested first**, then Mac and Linux.

## Platforms

| Part | Supported |
|---|---|
| Phone | Android. Pritam has no iPhone, so iPhone is out of scope for now. Flutter keeps it possible. |
| Windows | 10 and 11, 64-bit |
| Mac | Apple Silicon and Intel |
| Linux | Any distro for the service, including musl. The desktop window needs a normal desktop session. X11 and Wayland. |

The request was "all Windows, any type of Linux, plus Mac". The limits above were explained to Pritam.

## Included

- **Pairing** by QR code, with "type the address instead" as a fallback
- **Wi-Fi mode**, also over Tailscale
- **USB mode** through `adb`. The app uses USB when plugged in and returns to Wi-Fi when unplugged.
- **Several computers** on one phone, switched from the top bar
- **Button actions:** open an app, open a website, press a hotkey, run a command in a chosen folder, control media
- **Per-system actions:** one button can do different things on Windows, Mac and Linux
- **Second tap** for risky buttons. The second tap must come within 4 seconds.
- **Pages** of six buttons, and **templates:** Developer, Containers, Media, Video calls, Presenting, Browser
- **Live tiles:** CPU, memory, current song, volume, mic, Podman or Docker containers
- **Two themes:** Lit keys and Colour blocks, each in light and dark. Modes are System (default), Light and Dark.
- **Reorder buttons** by dragging, on the phone and in the desktop editor
- **Desktop app:** first run, permissions, button editor, templates, phones, activity, settings, tray or menu bar icon
- **Activity:** every press with phone, result, duration and output, kept for 7 days on the computer

## Later

Plugins, OBS control, use outside your own network, iPhone, more themes.

## Known limits, already explained

- **Windows:** volume level, mic state and song info take more work than on Mac or Linux. Show volume buttons instead of a slider until they are done. Windows blocks key presses into apps running as administrator.
- **Linux:** hotkeys need one `uinput` rule, installed once with the user's password. Some desktops, such as GNOME, hide tray icons without an extension.
- **Mac:** hotkeys need the Accessibility permission. Without a paid Apple developer account, macOS warns the first time the app is opened.
- **USB:** needs USB debugging on the phone and `adb` on the computer. Some phones need a driver on Windows.
