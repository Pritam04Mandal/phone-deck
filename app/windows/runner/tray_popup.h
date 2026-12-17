#ifndef RUNNER_TRAY_POPUP_H_
#define RUNNER_TRAY_POPUP_H_

#include <windows.h>

#include <string>
#include <vector>

// The small window of the tray icon runs in its own process. Two Flutter
// engines in one process share the code that talks to the graphics card, and
// crash when both draw at the same moment.

inline constexpr wchar_t kTrayPopupClass[] = L"PHONE_DECK_TRAY";

// Followed by the main window's handle as a number.
inline constexpr wchar_t kTrayPopupArgument[] = L"--tray-of";

// From the main window to the popup: the icon was clicked.
inline constexpr UINT kTrayPopupToggle = WM_APP + 1;

// From the popup to the main window, as WM_COPYDATA: open, at the section
// named in the data if there is any.
inline constexpr ULONG_PTR kTrayOpen = 1;

// From the popup to the main window: end the app.
inline constexpr UINT kExitMessage = WM_APP + 2;

// Runs the popup until the app ends. |arguments| are for Dart.
int RunTrayPopup(HWND owner, std::vector<std::string> arguments);

#endif  // RUNNER_TRAY_POPUP_H_
