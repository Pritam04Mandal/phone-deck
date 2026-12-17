# Where the work stopped

17 December 2026, phase 5 of `docs/technical-plan.md`: the desktop window on Windows. It is built and waits for Pritam to test it. Do not start phase 6 before they say so.

## What is there

- The window (`app/lib/src/desktop`): Buttons, Templates, Phones, Activity, Settings.
- The tray icon and its menu, one window at a time, and starting the service when it is not running (`host_windows.dart`, `app/windows/runner`). The tray menu is a second process on purpose: two Flutter engines in one process crashed.
- Four things the designs do not show, agreed with Pritam: an icon picker, "Add a button", renaming a page, and a second click to delete a page.

## Left out on purpose

- Wi-Fi: the Wi-Fi side of Phones and the Connections group in Settings.
- Updates, "Start when I log in" and Permissions in Settings, and the Welcome screens.
- The paired phones show the date they were paired, not their theme. The service does not know the theme.
- Activity shows what the button does now. The record of a press does not keep the command.

## Not tested yet

- The window together with a phone: Pair, Remove, and buttons changing on the phone after a save.
- Screens with scaling above 100%, or more than one screen.
- Mic mute in a real call or game, and the pause while the PC is locked.
- Mac and Linux.
