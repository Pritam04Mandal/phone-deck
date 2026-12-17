#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "tray_popup.h"
#include "utils.h"

namespace {

// The main window's handle if this process is only the tray's popup.
HWND PopupOwner() {
  for (int i = 1; i + 1 < __argc; ++i) {
    if (wcscmp(__wargv[i], kTrayPopupArgument) == 0) {
      return reinterpret_cast<HWND>(
          static_cast<UINT_PTR>(_wcstoui64(__wargv[i + 1], nullptr, 10)));
    }
  }
  return nullptr;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  if (HWND owner = PopupOwner()) {
    ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    const int result = RunTrayPopup(owner, GetCommandLineArguments());
    ::CoUninitialize();
    return result;
  }

  if (HWND owner = PopupOwner()) {
    ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    const int result = RunTrayPopup(owner, GetCommandLineArguments());
    ::CoUninitialize();
    return result;
  }

  // Only one window is open at a time. A second start brings it to the front.
  ::CreateMutex(nullptr, FALSE, L"PhoneDeck.Window");
  if (::GetLastError() == ERROR_ALREADY_EXISTS) {
    if (HWND open = ::FindWindow(L"FLUTTER_RUNNER_WIN32_WINDOW", kWindowTitle)) {
      DWORD process = 0;
      ::GetWindowThreadProcessId(open, &process);
      ::AllowSetForegroundWindow(process);
      ::PostMessage(open, ShowMessage(), 0, 0);
    }
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  project.set_dart_entrypoint_arguments(GetCommandLineArguments());

  // In the middle of the main screen, at the size of the designs if it fits.
  const double scale = ::GetDpiForSystem() / 96.0;
  RECT free;
  ::SystemParametersInfo(SPI_GETWORKAREA, 0, &free, 0);
  const int free_width = static_cast<int>((free.right - free.left) / scale);
  const int free_height = static_cast<int>((free.bottom - free.top) / scale);
  const int width = std::min(1296, free_width);
  const int height = std::min(899, free_height);
  Win32Window::Point origin(
      static_cast<int>(free.left / scale) + (free_width - width) / 2,
      static_cast<int>(free.top / scale) + (free_height - height) / 2);
  Win32Window::Size size(width, height);

  FlutterWindow window(project);
  if (!window.Create(kWindowTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
