# Where the work stopped

18 December 2026, version 0.2.0: phase 5 of `docs/technical-plan.md`, the desktop window on Windows, plus what Pritam asked for after trying it. Do not start phase 6 before they say so.

## What is there

- The window (`app/lib/src/desktop`): Buttons, Templates, Phones, Activity, Settings.
- The tray icon and its menu, one window at a time, and starting the service when it is not running (`host_windows.dart`, `app/windows/runner`). The tray menu is a second process on purpose: two Flutter engines in one process crashed.
- Asked for by Pritam after trying it: a screenshot button that saves and copies, hiding pages, Podman or Docker, and popups from Claude Code. None of these are in the designs. They reuse the parts that are there.
- Four things the designs do not show, agreed with Pritam: an icon picker, "Add a button", renaming a page, and a second click to delete a page.

## Left out on purpose

- Wi-Fi: the Wi-Fi side of Phones and the Connections group in Settings.
- Updates and Permissions in Settings, and the Welcome screens.
- The paired phones show the date they were paired, not their theme. The service does not know the theme.
- Activity shows what the button does now. The record of a press does not keep the command.

## Not tested yet

- The window together with a phone: Pair, Remove, and buttons changing on the phone after a save.
- Screens with scaling above 100%, or more than one screen.
- Mic mute in a real call or game, and the pause while the PC is locked.
- The popups on a real phone, and containers with a real Podman or Docker.
- Screenshots of full-screen games.
- Starting at sign-in: tested by turning it on and off, and by starting the app the way Windows does. Not yet by really signing out and in.
- Mac and Linux.
