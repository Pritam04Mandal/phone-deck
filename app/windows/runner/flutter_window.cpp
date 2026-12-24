#include "flutter_window.h"

#include <dwmapi.h>
#include <shobjidl.h>
#include <flutter/standard_method_codec.h>
#include <wrl/client.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "login.h"
#include "tray_popup.h"
#include "utils.h"

namespace {

// The window is not made smaller than this, so that everything fits.
constexpr double kLeastWidth = 1040;
constexpr double kLeastHeight = 640;

// Windows sends this when the taskbar starts again, without any icons.
UINT TaskbarCreatedMessage() {
  static const UINT message = RegisterWindowMessage(L"TaskbarCreated");
  return message;
}

// Lets the person choose a folder, starting at |now|. Empty if they did not.
std::string PickFolder(HWND owner, const std::string& now) {
  using Microsoft::WRL::ComPtr;
  ComPtr<IFileOpenDialog> dialog;
  if (FAILED(CoCreateInstance(CLSID_FileOpenDialog, nullptr, CLSCTX_ALL,
                              IID_PPV_ARGS(&dialog)))) {
    return "";
  }
  dialog->SetOptions(FOS_PICKFOLDERS | FOS_FORCEFILESYSTEM);
  wchar_t start[4096] = {};
  MultiByteToWideChar(CP_UTF8, 0, now.c_str(), -1, start, 4095);
  ComPtr<IShellItem> folder;
  if (SUCCEEDED(SHCreateItemFromParsingName(start, nullptr,
                                            IID_PPV_ARGS(&folder)))) {
    dialog->SetFolder(folder.Get());
  }
  ComPtr<IShellItem> chosen;
  wchar_t* path = nullptr;
  if (FAILED(dialog->Show(owner)) || FAILED(dialog->GetResult(&chosen)) ||
      FAILED(chosen->GetDisplayName(SIGDN_FILESYSPATH, &path))) {
    return "";
  }
  const std::string result = Utf8FromUtf16(path);
  CoTaskMemFree(path);
  return result;
}

}  // namespace

UINT ShowMessage() {
  static const UINT message = RegisterWindowMessage(L"PhoneDeck.Show");
  return message;
}

FlutterWindow::FlutterWindow(const flutter::DartProject& project, bool hidden)
    : hidden_(hidden), project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "phonedeck/window",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const std::string& method = call.method_name();
    const auto* on = std::get_if<bool>(call.arguments());
    if (method == "keep" && on) {
      keep_ = *on;
    } else if (method == "dark" && on) {
      SetDark(*on);
    } else if (method == "folder") {
      const auto* now = std::get_if<std::string>(call.arguments());
      const std::string folder = PickFolder(GetHandle(), now ? *now : "");
      result->Success(folder.empty() ? flutter::EncodableValue()
                                     : flutter::EncodableValue(folder));
      return;
    } else if (method == "login") {
      result->Success(flutter::EncodableValue(StartsAtLogin()));
      return;
    } else if (method == "setLogin" && on) {
      result->Success(flutter::EncodableValue(SetStartAtLogin(*on)));
      return;
    } else if (method == "exit") {
      PostMessage(GetHandle(), kExitMessage, 0, 0);
    } else {
      result->NotImplemented();
      return;
    }
    result->Success();
  });
  tray_ = std::make_unique<Tray>(GetHandle());

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // Started by Windows at sign-in, the app waits in the tray until it is opened.
  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    if (!hidden_) {
      this->Show();
    }
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::Open(const std::string& section) {
  if (!section.empty()) {
    channel_->InvokeMethod(
        "go", std::make_unique<flutter::EncodableValue>(section));
  }
  HWND window = GetHandle();
  ShowWindow(window, IsIconic(window) ? SW_RESTORE : SW_SHOW);
  SetForegroundWindow(window);
}

void FlutterWindow::SetDark(bool dark) {
  dark_ = dark;
  BOOL value = dark;
  // 20 is DWMWA_USE_IMMERSIVE_DARK_MODE, which older Windows SDKs do not name.
  DwmSetWindowAttribute(GetHandle(), 20, &value, sizeof(value));
  // Windows 10 only redraws the title bar when the window gains or loses focus.
  const BOOL active = GetForegroundWindow() == GetHandle();
  DefWindowProc(GetHandle(), WM_NCACTIVATE, !active, 0);
  DefWindowProc(GetHandle(), WM_NCACTIVATE, active, 0);
}

void FlutterWindow::OnDestroy() {
  tray_ = nullptr;
  channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == ShowMessage()) {
    Open("");
    return 0;
  }
  if (message == TaskbarCreatedMessage() && tray_) {
    tray_->AddIcon();
    return 0;
  }
  switch (message) {
    case Tray::kMessage:
      if (tray_) {
        tray_->OnMessage(lparam);
      }
      return 0;
    case WM_COPYDATA: {
      const auto* data = reinterpret_cast<COPYDATASTRUCT*>(lparam);
      if (data->dwData != kTrayOpen) {
        break;
      }
      Open(std::string(static_cast<const char*>(data->lpData), data->cbData));
      return TRUE;
    }
    case kExitMessage:
      DestroyWindow(hwnd);
      return 0;
    case WM_CLOSE:
      if (keep_) {
        ShowWindow(hwnd, SW_HIDE);
      } else if (channel_) {
        // Flutter stops the service, then asks to exit.
        ShowWindow(hwnd, SW_HIDE);
        channel_->InvokeMethod("quit", nullptr);
      }
      return 0;
    case WM_GETMINMAXINFO: {
      const double scale = GetDpiForWindow(hwnd) / 96.0;
      auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
      info->ptMinTrackSize.x = static_cast<LONG>(kLeastWidth * scale);
      info->ptMinTrackSize.y = static_cast<LONG>(kLeastHeight * scale);
      return 0;
    }
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_SETTINGCHANGE:
      if (tray_) {
        tray_->UpdateIcon();
      }
      break;
    case WM_DWMCOLORIZATIONCOLORCHANGED:
      // The title bar follows the theme of the window, not always the system's.
      SetDark(dark_);
      return 0;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
