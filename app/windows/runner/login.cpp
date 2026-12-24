#include "login.h"

#include <windows.h>

#include <string>

namespace {

// The entries Windows starts for this person when they sign in, without admin rights.
constexpr wchar_t kRun[] = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
// Where Task Manager keeps the entries that were turned off under Startup apps.
constexpr wchar_t kApproved[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run";
constexpr wchar_t kName[] = L"Phone Deck";

// What Windows runs: this app, in quotes in case its folder has spaces.
std::wstring Command() {
  wchar_t path[MAX_PATH * 4] = {};
  const DWORD n = GetModuleFileName(nullptr, path, MAX_PATH * 4);
  return L"\"" + std::wstring(path, n) + L"\" " + kHiddenArgument;
}

std::wstring Read() {
  wchar_t value[MAX_PATH * 4 + 64] = {};
  DWORD size = sizeof(value) - sizeof(wchar_t);
  if (RegGetValue(HKEY_CURRENT_USER, kRun, kName, RRF_RT_REG_SZ, nullptr, value,
                  &size) != ERROR_SUCCESS) {
    return L"";
  }
  return value;
}

// Task Manager stores 12 bytes. An odd first byte means turned off.
bool TurnedOff() {
  BYTE data[12] = {};
  DWORD size = sizeof(data);
  if (RegGetValue(HKEY_CURRENT_USER, kApproved, kName, RRF_RT_REG_BINARY,
                  nullptr, data, &size) != ERROR_SUCCESS) {
    return false;
  }
  return size > 0 && (data[0] & 1) != 0;
}

}  // namespace

bool StartsAtLogin() {
  return _wcsicmp(Read().c_str(), Command().c_str()) == 0 && !TurnedOff();
}

bool SetStartAtLogin(bool on) {
  // Turning it on here also undoes "Disabled" in Task Manager, for this entry only.
  RegDeleteKeyValue(HKEY_CURRENT_USER, kApproved, kName);
  if (!on) {
    const LSTATUS s = RegDeleteKeyValue(HKEY_CURRENT_USER, kRun, kName);
    return s == ERROR_SUCCESS || s == ERROR_FILE_NOT_FOUND;
  }
  const std::wstring command = Command();
  return RegSetKeyValue(HKEY_CURRENT_USER, kRun, kName, REG_SZ, command.c_str(),
                        static_cast<DWORD>((command.size() + 1) * sizeof(wchar_t))) ==
         ERROR_SUCCESS;
}
