#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

#include "tray.h"
#include "win32_window.h"

// The title, also used to find the window that is already open.
constexpr const wchar_t kWindowTitle[] = L"Phone Deck";

// Sent by a second start of the app, so that only one window is ever open.
UINT ShowMessage();

// Hosts the Flutter view of the main window, and owns the tray icon.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  // When |hidden|, the window is not shown until the person opens it from the tray.
  FlutterWindow(const flutter::DartProject& project, bool hidden);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // Shows the window again, at |section| unless it is empty.
  void Open(const std::string& section);
  void SetDark(bool dark);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::unique_ptr<Tray> tray_;
  // Whether closing the window leaves the app in the tray.
  bool keep_ = true;
  bool dark_ = false;
  const bool hidden_;

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
