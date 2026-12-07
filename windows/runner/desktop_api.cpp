#include "desktop_api.h"

#include <appmodel.h>

#include <algorithm>
#include <cwctype>

#include "utf8.h"

namespace keykey {

namespace {

void Ignore() {}
void IgnoreError(const FlutterError&) {}

// Hedef olamayacak pencereler: masaüstü ve görev çubuğu.
bool IsShellWindow(HWND window) {
  if (window == nullptr || window == ::GetShellWindow()) return true;
  wchar_t name[64] = {};
  ::GetClassNameW(window, name, 64);
  const std::wstring cls(name);
  return cls == L"Progman" || cls == L"WorkerW" || cls == L"Shell_TrayWnd" ||
         cls == L"Shell_SecondaryTrayWnd";
}

std::wstring ProcessFileName(DWORD process_id) {
  HANDLE process =
      ::OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, process_id);
  if (process == nullptr) return std::wstring();
  wchar_t path[MAX_PATH * 2] = {};
  DWORD size = MAX_PATH * 2;
  std::wstring name;
  if (::QueryFullProcessImageNameW(process, 0, path, &size)) {
    std::wstring full(path, size);
    const size_t slash = full.find_last_of(L"\\/");
    name = slash == std::wstring::npos ? full : full.substr(slash + 1);
    std::transform(name.begin(), name.end(), name.begin(),
                   [](wchar_t c) { return std::towlower(c); });
  }
  ::CloseHandle(process);
  return name;
}

}  // namespace

DesktopApiImpl::DesktopApiImpl(HWND window,
                               flutter::BinaryMessenger* messenger)
    : window_(window), events_(messenger) {}

DesktopApiImpl::~DesktopApiImpl() {
  if (hotkey_registered_) ::UnregisterHotKey(window_, kHotkeyId);
}

ErrorOr<bool> DesktopApiImpl::RegisterHotkey(int64_t modifiers,
                                             int64_t virtual_key) {
  if (hotkey_registered_) {
    ::UnregisterHotKey(window_, kHotkeyId);
    hotkey_registered_ = false;
  }
  hotkey_registered_ =
      ::RegisterHotKey(window_, kHotkeyId,
                       static_cast<UINT>(modifiers) | MOD_NOREPEAT,
                       static_cast<UINT>(virtual_key)) != FALSE;
  return hotkey_registered_;
}

std::optional<FlutterError> DesktopApiImpl::UnregisterHotkey() {
  if (hotkey_registered_) ::UnregisterHotKey(window_, kHotkeyId);
  hotkey_registered_ = false;
  return std::nullopt;
}

std::optional<FlutterError> DesktopApiImpl::EnterQuickFill() {
  quick_fill_ = true;
  return std::nullopt;
}

std::optional<FlutterError> DesktopApiImpl::ExitQuickFill() {
  quick_fill_ = false;
  return std::nullopt;
}

void DesktopApiImpl::Type(
    const TypeRequest& request,
    std::function<void(ErrorOr<TypeResult> reply)> result) {
  result(FlutterError("not-implemented"));
}

std::optional<FlutterError> DesktopApiImpl::SetTrayTexts(
    const std::string& open, const std::string& lock, const std::string& quit) {
  return std::nullopt;
}

std::optional<FlutterError> DesktopApiImpl::SetCloseToTray(bool enabled) {
  return std::nullopt;
}

std::optional<FlutterError> DesktopApiImpl::SetRunAtStartup(bool enabled) {
  return std::nullopt;
}

ErrorOr<bool> DesktopApiImpl::IsRunAtStartup() { return false; }

ErrorOr<bool> DesktopApiImpl::IsPackaged() {
  UINT32 length = 0;
  return ::GetCurrentPackageFullName(&length, nullptr) !=
         APPMODEL_ERROR_NO_PACKAGE;
}

std::optional<FlutterError> DesktopApiImpl::LaunchInstallerAndExit(
    const std::string& path) {
  return FlutterError("not-implemented");
}

std::optional<FlutterError> DesktopApiImpl::Quit() { return std::nullopt; }

std::optional<LRESULT> DesktopApiImpl::OnMessage(UINT message, WPARAM wparam,
                                                 LPARAM lparam) {
  if (message == WM_HOTKEY && wparam == kHotkeyId) {
    OnHotkey();
    return 0;
  }
  return std::nullopt;
}

void DesktopApiImpl::OnHotkey() {
  // Kip açıksa hedef değişmez; KeyKey yalnızca öne gelir.
  if (quick_fill_) {
    ::SetForegroundWindow(window_);
    return;
  }
  HWND foreground = ::GetForegroundWindow();
  if (foreground == nullptr || IsShellWindow(foreground)) return;
  DWORD process_id = 0;
  ::GetWindowThreadProcessId(foreground, &process_id);
  if (foreground == window_ || process_id == ::GetCurrentProcessId()) return;
  wchar_t title[512] = {};
  ::GetWindowTextW(foreground, title, 512);
  target_window_ = foreground;
  target_process_ = process_id;
  events_.OnHotkey(QuickFillTargetInfo(WideToUtf8(ProcessFileName(process_id)),
                                       WideToUtf8(title)),
                   Ignore, IgnoreError);
}

}  // namespace keykey
