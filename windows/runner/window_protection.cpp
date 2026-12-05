#include "window_protection.h"

#include <dwmapi.h>
#include <wtsapi32.h>

namespace keykey {
namespace {

void Ignore() {}
void IgnoreError(const FlutterError&) {}

// Eski SDK başlıklarında olmayabilir (Windows 11, 22000).
#ifndef DWMWA_CAPTION_COLOR
#define DWMWA_CAPTION_COLOR 35
#endif
#ifndef DWMWA_TEXT_COLOR
#define DWMWA_TEXT_COLOR 36
#endif
#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
#endif

// Dart'ın 0xAARRGGBB rengi -> Windows'un 0x00BBGGRR rengi.
COLORREF ToColorRef(int64_t argb) {
  const auto value = static_cast<uint32_t>(argb);
  return RGB((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF);
}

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

std::optional<FlutterError> WindowProtection::SetFrameColors(int64_t caption,
                                                             int64_t text,
                                                             bool dark) {
  caption_ = ToColorRef(caption);
  text_ = ToColorRef(text);
  dark_ = dark ? TRUE : FALSE;
  ReapplyFrame();
  // Windows 10 renkleri desteklemez; hata değil, sistem çubuğu kalır.
  return std::nullopt;
}

bool WindowProtection::ReapplyFrame() {
  if (!caption_) return false;
  DwmSetWindowAttribute(window_, DWMWA_USE_IMMERSIVE_DARK_MODE, &dark_,
                        sizeof(dark_));
  COLORREF caption = *caption_;
  DwmSetWindowAttribute(window_, DWMWA_CAPTION_COLOR, &caption,
                        sizeof(caption));
  DwmSetWindowAttribute(window_, DWMWA_TEXT_COLOR, &text_, sizeof(text_));
  return true;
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
