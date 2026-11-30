#ifndef RUNNER_CLIPBOARD_API_H_
#define RUNNER_CLIPBOARD_API_H_

#include <windows.h>

#include <optional>
#include <string>
#include <vector>

#include "platform_api.g.h"

namespace keykey {

// Hassas metni panoya kopyalar: Windows'un pano geçmişine (Win+V) ve bulut
// panosuna girmez, süre dolunca hâlâ bizim kopyamızsa silinir. Kurallar
// güvenlik tasarımı belgesinin Pano bölümünde ve resources/docs/windows.md,
// "Korunan pano".
class WindowsClipboard : public ClipboardApi {
 public:
  explicit WindowsClipboard(HWND window);
  ~WindowsClipboard() override;

  std::optional<FlutterError> CopySensitive(const std::string& text,
                                            int64_t clear_after_millis) override;
  ErrorOr<std::optional<std::vector<uint8_t>>> ReadImagePng() override;
  std::optional<FlutterError> ClearReadImage() override;

  // Pencere kapanırken çağrılır: pano hâlâ bizim kopyamızı taşıyorsa siler.
  void ClearIfOurs();

 private:
  static void CALLBACK OnTimer(HWND, UINT, UINT_PTR id, DWORD);

  HWND window_;
  UINT_PTR timer_ = 0;
  // Bizim kopyamızdan sonraki pano sıra numarası; 0 ise kopya yok.
  DWORD sequence_ = 0;
  // Son okunan görselin pano sıra numarası; 0 ise okunan görsel yok.
  DWORD read_sequence_ = 0;
};

}  // namespace keykey

#endif  // RUNNER_CLIPBOARD_API_H_
