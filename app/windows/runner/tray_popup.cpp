#include "tray_popup.h"

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <flutter_windows.h>
#include <shellapi.h>

#include <algorithm>
#include <memory>
#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "tray.h"

namespace {

// Logical pixels. The width and the corners are the ones of the design.
constexpr double kWidth = 320;
constexpr double kFirstHeight = 400;
constexpr double kCorner = 22;
constexpr double kMargin = 12;

// A click on the icon first takes the focus away, which hides the window.
// Without this pause the same click would open it again.
constexpr ULONGLONG kReopenAfterMs = 250;

class TrayPopup {
 public:
  explicit TrayPopup(HWND owner) : owner_(owner) {}
  ~TrayPopup();

  bool Create(std::vector<std::string> arguments);

 private:
  static LRESULT CALLBACK WndProc(HWND window, UINT message, WPARAM wparam,
                                  LPARAM lparam) noexcept;
  void Toggle();
  void Place(double height);
  void Hide();
  void Open(const std::string& section);

  HWND owner_;
  HWND window_ = nullptr;
  ULONGLONG hidden_at_ = 0;
  std::unique_ptr<flutter::FlutterViewController> controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

TrayPopup::~TrayPopup() {
  channel_ = nullptr;
  controller_ = nullptr;
  if (window_) {
    SetWindowLongPtr(window_, GWLP_USERDATA, 0);
    DestroyWindow(window_);
  }
}

bool TrayPopup::Create(std::vector<std::string> arguments) {
  HINSTANCE instance = GetModuleHandle(nullptr);
  WNDCLASS window_class{};
  window_class.hCursor = LoadCursor(nullptr, IDC_ARROW);
  window_class.lpszClassName = kTrayPopupClass;
  window_class.style = CS_HREDRAW | CS_VREDRAW | CS_DROPSHADOW;
  window_class.hInstance = instance;
  window_class.lpfnWndProc = WndProc;
  RegisterClass(&window_class);

  window_ = CreateWindowEx(WS_EX_TOOLWINDOW | WS_EX_TOPMOST, kTrayPopupClass,
                           L"Phone Deck menu", WS_POPUP, 0, 0,
                           static_cast<int>(kWidth),
                           static_cast<int>(kFirstHeight), nullptr, nullptr,
                           instance, nullptr);
  if (!window_) {
    return false;
  }
  SetWindowLongPtr(window_, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));

  flutter::DartProject project(L"data");
  project.set_dart_entrypoint("trayMain");
  project.set_dart_entrypoint_arguments(std::move(arguments));
  controller_ = std::make_unique<flutter::FlutterViewController>(
      static_cast<int>(kWidth), static_cast<int>(kFirstHeight), project);
  if (!controller_->engine() || !controller_->view()) {
    return false;
  }
  RegisterPlugins(controller_->engine());
  SetParent(controller_->view()->GetNativeWindow(), window_);
  ShowWindow(controller_->view()->GetNativeWindow(), SW_SHOW);

  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      controller_->engine()->messenger(), "phonedeck/window",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const std::string& method = call.method_name();
    if (method == "place") {
      if (const auto* height = std::get_if<double>(call.arguments())) {
        Place(*height);
      }
    } else if (method == "hide") {
      Hide();
    } else if (method == "open") {
      const auto* section = std::get_if<std::string>(call.arguments());
      Open(section ? *section : std::string());
    } else if (method == "exit") {
      PostMessage(owner_, kExitMessage, 0, 0);
    } else {
      result->NotImplemented();
      return;
    }
    result->Success();
  });
  return true;
}

void TrayPopup::Toggle() {
  if (IsWindowVisible(window_)) {
    Hide();
  } else if (GetTickCount64() - hidden_at_ >= kReopenAfterMs && channel_) {
    // Flutter asks the service first, then says how high the window must be.
    channel_->InvokeMethod("show", nullptr);
  }
}

// Opens the window next to the icon, inside the part of the screen that the
// taskbar leaves free.
void TrayPopup::Place(double height) {
  NOTIFYICONIDENTIFIER id{};
  id.cbSize = sizeof(id);
  id.hWnd = owner_;
  id.uID = Tray::kIconId;
  RECT icon;
  if (FAILED(Shell_NotifyIconGetRect(&id, &icon))) {
    POINT cursor;
    GetCursorPos(&cursor);
    icon = {cursor.x, cursor.y, cursor.x, cursor.y};
  }
  HMONITOR monitor = MonitorFromRect(&icon, MONITOR_DEFAULTTONEAREST);
  MONITORINFO info{};
  info.cbSize = sizeof(info);
  GetMonitorInfo(monitor, &info);
  const RECT& free = info.rcWork;
  const double scale = FlutterDesktopGetDpiForMonitor(monitor) / 96.0;
  const int margin = static_cast<int>(kMargin * scale);
  const int w = static_cast<int>(kWidth * scale);
  const int h = std::min<int>(static_cast<int>(height * scale),
                              free.bottom - free.top - 2 * margin);
  const int x = std::clamp<int>((icon.left + icon.right - w) / 2,
                                free.left + margin, free.right - margin - w);
  const bool below =
      (icon.top + icon.bottom) / 2 > (free.top + free.bottom) / 2;
  const int y = below ? free.bottom - margin - h : free.top + margin;

  const int corner = static_cast<int>(2 * kCorner * scale);
  // The window owns the region from here on.
  SetWindowRgn(window_, CreateRoundRectRgn(0, 0, w + 1, h + 1, corner, corner),
               FALSE);
  MoveWindow(controller_->view()->GetNativeWindow(), 0, 0, w, h, TRUE);
  SetWindowPos(window_, HWND_TOPMOST, x, y, w, h, SWP_SHOWWINDOW);
  SetForegroundWindow(window_);
  SetFocus(controller_->view()->GetNativeWindow());
}

void TrayPopup::Hide() {
  if (!IsWindowVisible(window_)) {
    return;
  }
  hidden_at_ = GetTickCount64();
  ShowWindow(window_, SW_HIDE);
  if (channel_) {
    channel_->InvokeMethod("hidden", nullptr);
  }
}

void TrayPopup::Open(const std::string& section) {
  // Pass on the right to come to the front while this window still has it.
  DWORD process = 0;
  GetWindowThreadProcessId(owner_, &process);
  AllowSetForegroundWindow(process);
  Hide();
  COPYDATASTRUCT data{};
  data.dwData = kTrayOpen;
  data.cbData = static_cast<DWORD>(section.size());
  data.lpData = const_cast<char*>(section.data());
  SendMessageTimeout(owner_, WM_COPYDATA, reinterpret_cast<WPARAM>(window_),
                     reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG, 2000,
                     nullptr);
}

// static
LRESULT CALLBACK TrayPopup::WndProc(HWND window, UINT message, WPARAM wparam,
                                    LPARAM lparam) noexcept {
  auto* popup =
      reinterpret_cast<TrayPopup*>(GetWindowLongPtr(window, GWLP_USERDATA));
  if (popup && popup->controller_) {
    std::optional<LRESULT> result =
        popup->controller_->HandleTopLevelWindowProc(window, message, wparam,
                                                     lparam);
    if (result) {
      return *result;
    }
    switch (message) {
      case kTrayPopupToggle:
        popup->Toggle();
        return 0;
      case WM_ACTIVATE:
        if (LOWORD(wparam) == WA_INACTIVE) {
          popup->Hide();
        }
        return 0;
      case WM_CLOSE:
        popup->Hide();
        return 0;
    }
  }
  return DefWindowProc(window, message, wparam, lparam);
}

}  // namespace

int RunTrayPopup(HWND owner, std::vector<std::string> arguments) {
  TrayPopup popup(owner);
  if (!popup.Create(std::move(arguments))) {
    return EXIT_FAILURE;
  }
  MSG msg;
  while (GetMessage(&msg, nullptr, 0, 0)) {
    TranslateMessage(&msg);
    DispatchMessage(&msg);
  }
  return EXIT_SUCCESS;
}
