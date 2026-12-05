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
  std::optional<FlutterError> SetFrameColors(int64_t caption, int64_t text,
                                             bool dark) override;

  // Windows renkleri değişince (WM_DWMCOLORIZATIONCOLORCHANGED) Dart'ın
  // seçtiği çerçeve renklerini yeniden uygular. Dart henüz renk
  // göndermediyse false; o zaman sistemin teması uygulanır.
  bool ReapplyFrame();

  // Üst düzey pencerenin her iletisi buraya da gelir; yalnızca izlenir.
  void OnMessage(UINT message, WPARAM wparam, LPARAM lparam);

 private:
  HWND window_;
  WindowEventsApi events_;
  HPOWERNOTIFY display_notification_ = nullptr;
  HPOWERNOTIFY suspend_notification_ = nullptr;
  bool session_registered_ = false;
  // Dart'ın son gönderdiği çerçeve renkleri (COLORREF).
  std::optional<COLORREF> caption_;
  COLORREF text_ = 0;
  BOOL dark_ = FALSE;
};

}  // namespace keykey

#endif  // RUNNER_WINDOW_PROTECTION_H_
