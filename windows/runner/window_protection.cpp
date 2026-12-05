#include "window_protection.h"

#include <wtsapi32.h>

namespace keykey {
namespace {

void Ignore() {}
void IgnoreError(const FlutterError&) {}

}  // namespace

WindowProtection::WindowProtection(HWND window,
                                   flutter::BinaryMessenger* messenger)
    : window_(window), events_(messenger) {
  SetCaptureProtection(true);
  session_registered_ =
      WTSRegisterSessionNotification(window_, NOTIFY_FOR_THIS_SESSION) != 0;
  // Kayıt anında Windows ekranın o anki durumunu bir kez gönderir; açıksa
  // (1) yok sayılır.
  display_notification_ = RegisterPowerSettingNotification(
      window_, &GUID_CONSOLE_DISPLAY_STATE, DEVICE_NOTIFY_WINDOW_HANDLE);
  // Modern Standby'da kapak kapanınca bu olay gelmeyebilir; ekranın
  // kapanması ve oturum kilidi onu karşılar.
  suspend_notification_ =
      RegisterSuspendResumeNotification(window_, DEVICE_NOTIFY_WINDOW_HANDLE);
}

WindowProtection::~WindowProtection() {
  if (session_registered_) WTSUnRegisterSessionNotification(window_);
  if (display_notification_ != nullptr) {
    UnregisterPowerSettingNotification(display_notification_);
  }
  if (suspend_notification_ != nullptr) {
    UnregisterSuspendResumeNotification(suspend_notification_);
  }
}

std::optional<FlutterError> WindowProtection::SetCaptureProtection(
    bool enabled) {
  if (!SetWindowDisplayAffinity(window_,
                                enabled ? WDA_EXCLUDEFROMCAPTURE : WDA_NONE)) {
    return FlutterError("affinity-failed");
  }
  return std::nullopt;
}

void WindowProtection::OnMessage(UINT message, WPARAM wparam, LPARAM lparam) {
  switch (message) {
    case WM_WTSSESSION_CHANGE:
      if (wparam == WTS_SESSION_LOCK) {
        events_.OnSessionLocked(Ignore, IgnoreError);
      }
      break;
    case WM_POWERBROADCAST:
      if (wparam == PBT_APMSUSPEND) {
        events_.OnSuspend(Ignore, IgnoreError);
      } else if (wparam == PBT_POWERSETTINGCHANGE && lparam != 0) {
        const auto* setting =
            reinterpret_cast<const POWERBROADCAST_SETTING*>(lparam);
        if (IsEqualGUID(setting->PowerSetting, GUID_CONSOLE_DISPLAY_STATE) &&
            setting->DataLength >= sizeof(DWORD) &&
            *reinterpret_cast<const DWORD*>(setting->Data) == 0) {
          events_.OnDisplayOff(Ignore, IgnoreError);
        }
      }
      break;
  }
}

}  // namespace keykey
