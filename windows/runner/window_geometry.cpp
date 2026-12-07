#include "window_geometry.h"

#include <shlobj.h>

#include <cstdlib>
#include <fstream>
#include <sstream>
#include <string>
#include <system_error>

namespace keykey {

namespace {

// Mantıksal piksel (96 DPI) cinsinden en küçük istemci alanı.
constexpr int kMinWidth = 360;
constexpr int kMinHeight = 600;
// Dosyadan gelen değerler için üst sınır (bozuk dosyaya karşı).
constexpr long kMaxExtent = 32768;
// Başlık çubuğunun en az bu kadarı bir ekranın çalışma alanında görünmeli.
constexpr long kVisibleTitle = 100;

}  // namespace

WindowGeometry::WindowGeometry(HWND window) : window_(window) {}

std::optional<std::filesystem::path> WindowGeometry::FilePath() {
  PWSTR roaming = nullptr;
  if (FAILED(::SHGetKnownFolderPath(FOLDERID_RoamingAppData, KF_FLAG_DEFAULT,
                                    nullptr, &roaming))) {
    ::CoTaskMemFree(roaming);
    return std::nullopt;
  }
  std::filesystem::path path(roaming);
  ::CoTaskMemFree(roaming);
  // Runner.rc'deki CompanyName ve ProductName; path_provider da bunları
  // kullanır.
  return path / L"aaudraa" / L"KeyKey" / L"window_geometry";
}

std::optional<RECT> WindowGeometry::Parse(const std::string& text) {
  std::istringstream in(text);
  long left, top, right, bottom;
  if (!(in >> left >> top >> right >> bottom)) return std::nullopt;
  std::string rest;
  if (in >> rest) return std::nullopt;  // Fazladan veri: dosya bizim değil.
  const long width = right - left;
  const long height = bottom - top;
  if (std::abs(left) > kMaxExtent || std::abs(top) > kMaxExtent ||
      width < kMinWidth / 2 || height < kMinHeight / 2 ||
      width > kMaxExtent || height > kMaxExtent) {
    return std::nullopt;
  }
  return RECT{left, top, right, bottom};
}

void WindowGeometry::Restore() {
  const auto path = FilePath();
  if (!path) return;
  std::ifstream file(*path);
  if (!file) return;
  std::string text((std::istreambuf_iterator<char>(file)),
                   std::istreambuf_iterator<char>());
  const auto rect = Parse(text.substr(0, 128));
  if (!rect) return;

  // Ekran çıkarıldıysa ya da çözünürlük değiştiyse başlık çubuğu bir
  // ekranın çalışma alanında görünmüyor olabilir: varsayılan kalır.
  HMONITOR monitor = ::MonitorFromRect(&*rect, MONITOR_DEFAULTTONULL);
  if (monitor == nullptr) return;
  MONITORINFO info{sizeof(info)};
  if (!::GetMonitorInfoW(monitor, &info)) return;
  const RECT title{rect->left, rect->top, rect->right, rect->top + 32};
  RECT visible;
  if (!::IntersectRect(&visible, &title, &info.rcWork) ||
      visible.right - visible.left < kVisibleTitle) {
    return;
  }

  // Başka DPI'lı bir ekrana geçince Windows boyutu ölçekler
  // (WM_DPICHANGED); ikinci çağrı kayıtlı boyutu yeniden verir.
  for (int i = 0; i < 2; i++) {
    ::SetWindowPos(window_, nullptr, rect->left, rect->top,
                   rect->right - rect->left, rect->bottom - rect->top,
                   SWP_NOZORDER | SWP_NOACTIVATE);
  }
  Remember();
}

void WindowGeometry::Remember() {
  if (suspended_ || ::IsIconic(window_) || ::IsZoomed(window_)) return;
  RECT rect;
  if (::GetWindowRect(window_, &rect)) normal_ = rect;
}

void WindowGeometry::Save() const {
  if (!normal_) return;
  const auto path = FilePath();
  if (!path) return;
  std::error_code error;
  std::filesystem::create_directories(path->parent_path(), error);
  if (error) return;
  std::ofstream file(*path, std::ios::trunc);
  if (!file) return;
  file << normal_->left << ' ' << normal_->top << ' ' << normal_->right << ' '
       << normal_->bottom << '\n';
}

std::optional<LRESULT> WindowGeometry::OnMessage(UINT message, WPARAM wparam,
                                                 LPARAM lparam) {
  switch (message) {
    case WM_GETMINMAXINFO: {
      // En küçük istemci alanı 360 × 600 mantıksal piksel; çerçeve eklenir.
      const UINT dpi = ::GetDpiForWindow(window_);
      RECT frame{0, 0, ::MulDiv(kMinWidth, dpi, 96),
                 ::MulDiv(kMinHeight, dpi, 96)};
      ::AdjustWindowRectExForDpi(
          &frame, static_cast<DWORD>(::GetWindowLongW(window_, GWL_STYLE)),
          FALSE, static_cast<DWORD>(::GetWindowLongW(window_, GWL_EXSTYLE)),
          dpi);
      auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
      info->ptMinTrackSize.x = frame.right - frame.left;
      info->ptMinTrackSize.y = frame.bottom - frame.top;
      return 0;
    }
    case WM_WINDOWPOSCHANGED:
      Remember();
      break;
    case WM_ENDSESSION:
      // Oturum kapanırken pencere yok edilmeden süreç biter.
      if (wparam) Save();
      break;
    case WM_DESTROY:
      Save();
      break;
  }
  return std::nullopt;
}

}  // namespace keykey
