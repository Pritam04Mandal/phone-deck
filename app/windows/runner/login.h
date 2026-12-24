#ifndef RUNNER_LOGIN_H_
#define RUNNER_LOGIN_H_

// Given to the app when Windows starts it at sign-in: it starts in the tray, without the window.
constexpr const wchar_t kHiddenArgument[] = L"--hidden";

// Whether Windows starts this copy of the app when the person signs in.
// Not when the entry belongs to another copy, or was turned off in Task Manager.
bool StartsAtLogin();

// Adds or removes the entry for this copy of the app. True when it worked.
bool SetStartAtLogin(bool on);

#endif  // RUNNER_LOGIN_H_
