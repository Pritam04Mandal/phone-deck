#include "tray.h"

#include "resource.h"
#include "tray_popup.h"

namespace {

bool TaskbarIsLight() {
  DWORD light = 0, size = sizeof(light);
  return RegGetValue(HKEY_CURRENT_USER,
                     L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\"
                     L"Personalize",
                     L"SystemUsesLightTheme", RRF_RT_REG_DWORD, nullptr, &light,
                     &size) == ERROR_SUCCESS &&
         light != 0;
}

}  // namespace

Tray::Tray(HWND owner) : owner_(owner) {
  // Whatever way this app ends, the popup ends with it.
  job_ = CreateJobObject(nullptr, nullptr);
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits{};
  limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  SetInformationJobObject(job_, JobObjectExtendedLimitInformation, &limits,
                          sizeof(limits));
  AddIcon();
}

Tray::~Tray() {
  NOTIFYICONDATA data = Data();
  Shell_NotifyIcon(NIM_DELETE, &data);
  if (icon_) {
    DestroyIcon(icon_);
  }
  if (popup_) {
    CloseHandle(popup_);
  }
  if (job_) {
    CloseHandle(job_);
  }
}

NOTIFYICONDATA Tray::Data() const {
  NOTIFYICONDATA data{};
  data.cbSize = sizeof(data);
  data.hWnd = owner_;
  data.uID = kIconId;
  return data;
}

HICON Tray::LoadTrayIcon() const {
  return static_cast<HICON>(
      LoadImage(GetModuleHandle(nullptr),
                MAKEINTRESOURCE(TaskbarIsLight() ? IDI_TRAY_DARK
                                                 : IDI_TRAY_LIGHT),
                IMAGE_ICON, GetSystemMetrics(SM_CXSMICON),
                GetSystemMetrics(SM_CYSMICON), LR_DEFAULTCOLOR));
}

void Tray::AddIcon() {
  if (icon_) {
    DestroyIcon(icon_);
  }
  icon_ = LoadTrayIcon();
  NOTIFYICONDATA data = Data();
  data.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP;
  data.uCallbackMessage = kMessage;
  data.hIcon = icon_;
  wcscpy_s(data.szTip, L"Phone Deck");
  Shell_NotifyIcon(NIM_ADD, &data);
  data.uVersion = NOTIFYICON_VERSION_4;
  Shell_NotifyIcon(NIM_SETVERSION, &data);
}

void Tray::UpdateIcon() {
  HICON old = icon_;
  icon_ = LoadTrayIcon();
  NOTIFYICONDATA data = Data();
  data.uFlags = NIF_ICON;
  data.hIcon = icon_;
  Shell_NotifyIcon(NIM_MODIFY, &data);
  if (old) {
    DestroyIcon(old);
  }
}

void Tray::OnMessage(LPARAM lparam) {
  switch (LOWORD(lparam)) {
    case NIN_SELECT:
    case NIN_KEYSELECT:
    case WM_CONTEXTMENU:
      Toggle();
      break;
  }
}

void Tray::Toggle() {
  if (popup_ && WaitForSingleObject(popup_, 0) == WAIT_TIMEOUT) {
    // The click gave this app the right to come to the front. Pass it on.
    AllowSetForegroundWindow(GetProcessId(popup_));
    // Not found means it is still starting, and then it opens by itself.
    if (HWND window = FindWindow(kTrayPopupClass, nullptr)) {
      PostMessage(window, kTrayPopupToggle, 0, 0);
    }
    return;
  }
  StartPopup();
}

// Starts this same program again, with the same arguments and one more.
bool Tray::StartPopup() {
  if (popup_) {
    CloseHandle(popup_);
    popup_ = nullptr;
  }
  std::wstring command(GetCommandLineW());
  command += L" ";
  command += kTrayPopupArgument;
  command += L" ";
  command += std::to_wstring(reinterpret_cast<UINT_PTR>(owner_));

  wchar_t program[MAX_PATH];
  const DWORD length = GetModuleFileName(nullptr, program, MAX_PATH);
  if (length == 0 || length == MAX_PATH) {
    return false;
  }
  STARTUPINFO startup{};
  startup.cb = sizeof(startup);
  PROCESS_INFORMATION process{};
  // Suspended, so that it belongs to the job before it does anything.
  if (!CreateProcess(program, command.data(), nullptr, nullptr, FALSE,
                     CREATE_SUSPENDED, nullptr, nullptr, &startup, &process)) {
    return false;
  }
  AssignProcessToJobObject(job_, process.hProcess);
  AllowSetForegroundWindow(process.dwProcessId);
  ResumeThread(process.hThread);
  CloseHandle(process.hThread);
  popup_ = process.hProcess;
  return true;
}
