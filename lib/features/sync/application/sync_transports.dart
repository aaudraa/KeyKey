import 'package:keykey/core/network/drive_client.dart';
import 'package:keykey/core/network/sync_transport.dart';
import 'package:keykey/core/network/webdav_client.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/features/settings/data/app_settings.dart';

/// Senkron bilgisinin türüne göre taşıyıcı: kendi sunucusu için WebDAV,
/// Google Drive için Drive istemcisi.
SyncTransport Function(SyncSettings settings) syncTransports(DriveAuth auth) =>
    (settings) => switch (settings) {
      WebDavSyncSettings() => WebDavClient(
        folder: settings.folder,
        username: settings.username,
        password: settings.appPassword,
      ),
      DriveSyncSettings(:final account) => DriveClient(
        account: account,
        token: driveTokenSource(auth, account),
      ),
    };

/// Eşitlemenin Drive izni. Her zaman **etkileşimsiz** istenir: eşitleme
/// açılışta, değişiklikte ya da öne gelince kendiliğinden başlar ve Google'ın
/// izin ekranını kendiliğinden açmamalı. İzin ekranı gerekiyorsa eşitleme
/// `consentRequired` ile durur; kullanıcı "Yeniden bağlan"a dokunur.
///
/// `renew` iken Drive son izni reddetmiştir; o izin önce Android'in
/// önbelleğinden atılır.
DriveTokenSource driveTokenSource(DriveAuth auth, String account) {
  String? last;
  return ({required renew}) async {
    final previous = last;
    last = null;
    if (renew && previous != null) await auth.clearToken(previous);
    final result = await auth.authorize(account, interactive: false);
    switch (result) {
      case DriveAuthorized(:final token):
        last = token;
        return token;
      case DriveConsentRequired():
        throw const SyncTransportException(SyncFailureKind.consentRequired);
      case DriveAuthUnavailable():
        throw const SyncTransportException(SyncFailureKind.googleUnavailable);
      case DriveAuthCancelled() || DriveAuthFailed():
        throw const SyncTransportException(SyncFailureKind.unauthorized);
    }
  };
}
