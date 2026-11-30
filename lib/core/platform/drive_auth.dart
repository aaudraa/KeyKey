import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Google Drive yetkilendirmesinin sonucu.
sealed class DriveAuthorization {
  const new();
}

/// Erişim izni alındı. İzin yalnızca bellekte tutulur.
final class DriveAuthorized extends DriveAuthorization {
  const new(this.token);

  final String token;

  /// İzin günlüğe ya da hata mesajına düşmesin.
  @override
  String toString() => 'DriveAuthorized';
}

/// Google'ın izin ekranı gerekiyor ama istek etkileşimsizdi. Kullanıcı
/// "Yeniden bağlan"a dokununca etkileşimli istenir.
final class DriveConsentRequired extends DriveAuthorization {
  const new();
}

/// Kullanıcı hesap seçiciden ya da izin ekranından vazgeçti.
final class DriveAuthCancelled extends DriveAuthorization {
  const new();
}

/// Google Play hizmetleri yok ya da kullanılamıyor.
final class DriveAuthUnavailable extends DriveAuthorization {
  const new();
}

/// Başka bir hata.
final class DriveAuthFailed extends DriveAuthorization {
  const new();
}

/// Google Drive senkronu için Google yetkilendirmesi. Tasarım:
/// `resources/docs/google-drive.md`, "Yetkilendirme köprüsü".
///
/// [chooseAccount] ve etkileşimli [authorize] ayrı etkinlik açar; çağıran
/// onları `ExternalActivityGate` içinde yürütür. Etkileşimli [authorize]
/// yalnızca kullanıcının dokunduğu bir düğmeden çağrılır.
abstract interface class DriveAuth {
  /// Google Play hizmetleri var ve kullanılabilir mi.
  Future<bool> isAvailable();

  /// Android'in hesap seçicisi. Seçilen hesabın e-postası; vazgeçilirse ya
  /// da açılamazsa `null`.
  Future<String?> chooseAccount();

  /// [account] için erişim izni.
  Future<DriveAuthorization> authorize(
    String account, {
    required bool interactive,
  });

  /// Drive'ın reddettiği izni Android'in önbelleğinden atar.
  Future<void> clearToken(String token);

  /// Senkron kapatılınca bu cihazda saklanan izni siler (masaüstünde
  /// yenileme jetonu). Google'da iptal edilmez; Android'de saklanan bir şey
  /// yok.
  Future<void> forget(String account);
}

/// Pigeon'un ürettiği `DriveAuthResult`'ın `toString`'i izni yazar; bu yüzden
/// o sınıf bu dosyadan dışarı çıkmaz, dışarıya izni gizleyen
/// [DriveAuthorization] döner. Bir test bunu denetler.
final class PigeonDriveAuth implements DriveAuth {
  new([DriveAuthApi? api]) : _api = api ?? DriveAuthApi();

  final DriveAuthApi _api;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _api.isAvailable();
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<String?> chooseAccount() async {
    try {
      final account = await _api.chooseAccount();
      return account == null || account.trim().isEmpty ? null : account;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<DriveAuthorization> authorize(
    String account, {
    required bool interactive,
  }) async {
    final DriveAuthResult result;
    try {
      result = await _api.authorize(account, interactive);
    } on PlatformException {
      return const DriveAuthFailed();
    }
    final token = result.token;
    return switch (result.status) {
      DriveAuthStatus.ok when token != null && token.isNotEmpty =>
        DriveAuthorized(token),
      DriveAuthStatus.consentRequired => const DriveConsentRequired(),
      DriveAuthStatus.cancelled => const DriveAuthCancelled(),
      DriveAuthStatus.unavailable => const DriveAuthUnavailable(),
      _ => const DriveAuthFailed(),
    };
  }

  @override
  Future<void> clearToken(String token) async {
    try {
      await _api.clearToken(token);
    } on PlatformException {
      // Atılamayan izin bir sonraki istekte yine reddedilir; eşitleme
      // "yetki" hatasıyla durur.
    }
  }

  @override
  Future<void> forget(String account) async {}
}

/// `main` doldurur, testler kendi sahtesini verir.
final driveAuthProvider = Provider<DriveAuth>(
  (ref) => throw UnimplementedError('Drive köprüsü sağlanmadı.'),
);
