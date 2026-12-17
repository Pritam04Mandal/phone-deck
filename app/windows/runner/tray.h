#ifndef RUNNER_TRAY_H_
#define RUNNER_TRAY_H_

#include <windows.h>
#include <shellapi.h>

#include <string>

// The icon in the taskbar. The small window that opens from it runs in a
// process of its own, see tray_popup.h. It starts the first time the icon is
// clicked, and Windows ends it together with this app.
class Tray {
 public:
  // Sent to |owner| when something happens to the icon.
  static constexpr UINT kMessage = WM_APP + 1;
  static constexpr UINT kIconId = 1;

  explicit Tray(HWND owner);
  ~Tray();

  Tray(const Tray&) = delete;
  Tray& operator=(const Tray&) = delete;

  // Puts the icon in the taskbar. Needed again when the taskbar restarts.
  void AddIcon();
  // Picks the light or dark icon again.
  void UpdateIcon();
  // Handles kMessage.
  void OnMessage(LPARAM lparam);

 private:
  void Toggle();
  bool StartPopup();
  NOTIFYICONDATA Data() const;
  HICON LoadTrayIcon() const;

  HWND owner_;
  HICON icon_ = nullptr;
  HANDLE job_ = nullptr;
  HANDLE popup_ = nullptr;
};

#endif  // RUNNER_TRAY_H_
