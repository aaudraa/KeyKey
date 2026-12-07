#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "app_packages_api.h"
#include "clipboard_api.h"
#include "web_link_api.h"
#include "window_protection.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project,
                             bool start_hidden)
    : start_hidden_(start_hidden), project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  // Kayıtlı boyut ve konum, Flutter görünümü kurulmadan önce: yüzey ilk
  // boyutla açılır.
  geometry_ = std::make_unique<keykey::WindowGeometry>(GetHandle());
  geometry_->Restore();

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  RegisterPlatformApis();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    if (!start_hidden_) this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::RegisterPlatformApis() {
  flutter::BinaryMessenger* messenger =
      flutter_controller_->engine()->messenger();
  biometric_ = std::make_unique<keykey::WindowsBiometric>(GetHandle());
  keykey::BiometricApi::SetUp(messenger, biometric_.get());
  clipboard_ = std::make_unique<keykey::WindowsClipboard>(GetHandle());
  web_links_ = std::make_unique<keykey::WindowsWebLinks>();
  app_packages_ = std::make_unique<keykey::WindowsAppPackages>();
  keykey::ClipboardApi::SetUp(messenger, clipboard_.get());
  keykey::WebLinkApi::SetUp(messenger, web_links_.get());
  keykey::AppPackagesApi::SetUp(messenger, app_packages_.get());
  window_protection_ =
      std::make_unique<keykey::WindowProtection>(GetHandle(), messenger);
  keykey::WindowApi::SetUp(messenger, window_protection_.get());
  desktop_ = std::make_unique<keykey::DesktopApiImpl>(GetHandle(), messenger,
                                                      geometry_.get());
  keykey::DesktopApi::SetUp(messenger, desktop_.get());
  browser_ =
      std::make_unique<keykey::BrowserPipeServer>(GetHandle(), messenger);
  keykey::BrowserApi::SetUp(messenger, browser_.get());
}

void FlutterWindow::OnDestroy() {
  // Kapanırken pano hâlâ bizim kopyamızı taşıyorsa silinir.
  if (clipboard_) clipboard_->ClearIfOurs();
  window_protection_ = nullptr;
  desktop_ = nullptr;
  browser_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Pencere boyutu ve konumu: en küçük boyut yanıtlanır, kapanışta yazılır.
  if (geometry_) {
    if (auto result = geometry_->OnMessage(message, wparam, lparam)) {
      return *result;
    }
  }
  // Uygulamanın teması sistemden farklı olabilir: Windows renkleri
  // değişince sistemin teması değil, uygulamanın çerçeve renkleri uygulanır.
  if (message == WM_DWMCOLORIZATIONCOLORCHANGED && window_protection_ &&
      window_protection_->ReapplyFrame()) {
    return 0;
  }
  // Kilit olayları (oturum kilidi, ekran, uyku) yalnızca izlenir.
  if (window_protection_) window_protection_->OnMessage(message, wparam, lparam);
  // Kısayol, hızlı doldurma kipi, bildirim alanı.
  if (desktop_) {
    if (auto result = desktop_->OnMessage(message, wparam, lparam)) {
      return *result;
    }
  }
  // Zen köprüsünden gelen olaylar.
  if (browser_) {
    if (auto result = browser_->OnMessage(message, wparam, lparam)) {
      return *result;
    }
  }
  // Windows Hello işinin sonucu Flutter'ın iş parçacığına döner.
  if (biometric_ && biometric_->OnMessage(message, lparam)) return 0;

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
