import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Uygulamanın çalıştığı platformda hangi özelliklerin bulunduğu.
///
/// Ekranlar neyi göstereceğine yalnızca buradan karar verir; platformun
/// adına kendileri bakmaz. Tasarım: `resources/docs/windows.md`, "Platform
/// ayrımı".
final class PlatformCapabilities {
  const new({
    required this.autofill,
    required this.passkeys,
    required this.cameraQr,
    required this.appMatching,
    required this.plainKeyboardSetting,
    required this.playServices,
    required this.windowsHello,
    required this.wideLayout,
    required this.clipboardImage,
    required this.desktopLockRules,
  });

  static const android = PlatformCapabilities(
    autofill: true,
    passkeys: true,
    cameraQr: true,
    appMatching: true,
    plainKeyboardSetting: true,
    playServices: true,
    windowsHello: false,
    wideLayout: false,
    clipboardImage: false,
    desktopLockRules: false,
  );

  static const windows = PlatformCapabilities(
    autofill: false,
    passkeys: false,
    cameraQr: false,
    appMatching: false,
    plainKeyboardSetting: false,
    playServices: false,
    windowsHello: true,
    wideLayout: true,
    clipboardImage: true,
    desktopLockRules: true,
  );

  /// Android'in otomatik doldurma servisi.
  final bool autofill;

  /// Android 14+'ın passkey sağlayıcısı.
  final bool passkeys;

  /// Kameradan QR okuma.
  final bool cameraQr;

  /// Uygulama ve site eşleştirmesi (Android paket adları).
  final bool appMatching;

  /// "Gizli olmayan kutularda normal klavye" ayarı (Android klavyeleri).
  final bool plainKeyboardSetting;

  /// Google Play hizmetleri açıklamaları.
  final bool playServices;

  /// Parmak izi yerine Windows Hello metinleri.
  final bool windowsHello;

  /// Geniş pencerede liste ve ayrıntı yan yana.
  final bool wideLayout;

  /// Panodaki görselden QR okuma.
  final bool clipboardImage;

  /// Pencere kuralları: arka plan süresi yalnızca simge durumunda işler,
  /// başka pencereye geçmek kilitlemez (resources/docs/windows.md, "Kilit").
  final bool desktopLockRules;
}

/// `bootstrap` platforma göre doldurur; varsayılan Android'dir.
final platformCapabilitiesProvider = Provider<PlatformCapabilities>(
  (ref) => PlatformCapabilities.android,
);
