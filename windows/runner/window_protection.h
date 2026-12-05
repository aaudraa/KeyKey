#ifndef RUNNER_WINDOW_PROTECTION_H_
#define RUNNER_WINDOW_PROTECTION_H_

#include <flutter/binary_messenger.h>
#include <windows.h>

#include <optional>

#include "platform_api.g.h"

namespace keykey {

// Pencerenin ekran yakalamasından gizlenmesi ve kasayı kilitlemesi gereken
// Windows olayları: oturum kilidi, ekranın kapanması, uyku. Tasarım:
// resources/docs/windows.md, "Ekran koruması" ve "Kilit".
class WindowProtection : public WindowApi {
 public:
  WindowProtection(HWND window, flutter::BinaryMessenger* messenger);
  ~WindowProtection() override;

  std::optional<FlutterError> SetCaptureProtection(bool enabled) override;

  // Üst düzey pencerenin her iletisi buraya da gelir; yalnızca izlenir.
  void OnMessage(UINT message, WPARAM wparam, LPARAM lparam);

 private:
  HWND window_;
  WindowEventsApi events_;
  HPOWERNOTIFY display_notification_ = nullptr;
  HPOWERNOTIFY suspend_notification_ = nullptr;
  bool session_registered_ = false;
};

}  // namespace keykey

#endif  // RUNNER_WINDOW_PROTECTION_H_
