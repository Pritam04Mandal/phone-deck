# Where the work stopped

17 December 2026, during phase 5 of `docs/technical-plan.md`: the desktop window on Windows.

## Done

- **Mic mute** covers every microphone, not only the Windows default. Not yet tried in a real call or game.
- **Gaming template:** `phonedeck template gaming` adds the Gaming and Games pages.
- **Private channel** (`service/internal/admin`, `service/internal/control`): the window and the typed commands use `control.sock` in the config folder. Phones cannot reach it. Dart can open it on Windows, so no named pipe is needed. Requests: `state`, `pair`, `phones`, `remove`, `remove-all`, `save`, `try`, `templates`, `activity`, `clear-activity`, `pause`, `quit`.
- **Six more templates**, and buttons and tiles pause while the PC is locked (`workWhenLocked` in `config.json` turns that off). The lock check was only tried on an unlocked PC.

## Started, not finished

Nothing opens yet. These files are written but were never analysed, tested or run:

- `app/lib/src/desktop/channel.dart`: the link to the service
- `app/lib/src/desktop/config.dart`: buttons, pages and typed commands
- `app/lib/src/desktop/desk.dart`: what the window shows and the changes it can ask for
- `app/lib/src/desktop/kit.dart`: buttons, text boxes, lists and switches
- `packages/deck_ui`: the colours `deskDark` and `deskLight`, and new icons
- `app/windows/`: Flutter's standard Windows files, unchanged

## Next

1. Run `flutter analyze`, then test `config.dart` (splitting and joining commands) and `desk.dart`.
2. Build the screens from `design/screens/desktop-*/`: the top menu, then Phones with a Pair button, the button editor (a drag starts after 6 px, Alt and an arrow key moves a button), Templates, Activity, Settings.
3. Start the window from `app/lib/main.dart` on Windows, and start the service if it is not running.
4. Tray icon and its menu in `app/windows/runner`, and keep only one window open.
5. Build with `flutter build windows` and test on the PC, then with the phone. Then stop for Pritam to test.

## To ask Pritam

- Choosing an icon for a button is not drawn. Show a proposal first.
- Adding a button, renaming a page and deleting a page are not drawn either.
- Wi-Fi is skipped for now, so the Wi-Fi parts of Phones and Settings would be left out.
