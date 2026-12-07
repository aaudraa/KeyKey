#ifndef RUNNER_WINDOW_GEOMETRY_H_
#define RUNNER_WINDOW_GEOMETRY_H_

#include <windows.h>

#include <filesystem>
#include <optional>
#include <string>

namespace keykey {

// Pencerenin boyutu ve konumu: kasanın dışında, uygulama klasöründeki
// `window_geometry` dosyasında yalnızca dört tamsayı (sol, üst, sağ, alt;
// ekran pikseli). Açılışta okunur, ekran dışındaysa varsayılan kalır,
// kapanışta yazılır. En küçük boyut 360 × 600. Tasarım:
// resources/docs/windows.md, "Geniş pencere düzeni".
class WindowGeometry {
 public:
  explicit WindowGeometry(HWND window);

  // Kayıtlı konum görünen bir ekrandaysa pencereyi oraya taşır.
  void Restore();

  // Üst düzey pencerenin her iletisi buraya da gelir. WM_GETMINMAXINFO'yu
  // yanıtlar (sonuç döner); öteki iletiler yalnızca izlenir.
  std::optional<LRESULT> OnMessage(UINT message, WPARAM wparam, LPARAM lparam);

  // Dosyanın yolu: %APPDATA%\aaudraa\KeyKey\window_geometry (path_provider'ın
  // uygulama klasörü; MSIX'te Windows paketin klasörüne yönlendirir).
  static std::optional<std::filesystem::path> FilePath();

  // Dosya içeriğini çözer; biçim ya da boyut tutmazsa boş.
  static std::optional<RECT> Parse(const std::string& text);

  // Hızlı doldurma kipinde pencerenin geçici boyutu kaydedilmez.
  void SetSuspended(bool suspended) { suspended_ = suspended; }

 private:
  void Remember();
  void Save() const;

  HWND window_;
  std::optional<RECT> normal_;
  bool suspended_ = false;
};

}  // namespace keykey

#endif  // RUNNER_WINDOW_GEOMETRY_H_
