import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/network/drive_client.dart';
import 'package:keykey/core/network/sync_transport.dart';
import 'package:keykey/core/network/webdav_client.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/sync/application/sync_transports.dart';

/// Kotlin köprüsünün yerine: verilen sonuçları sırayla döner, çağrıları
/// kaydeder.
final class _FakeDriveAuth implements DriveAuth {
  new(this.results);

  final List<DriveAuthorization> results;
  final interactive = <bool>[];
  final accounts = <String>[];
  final cleared = <String>[];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<String?> chooseAccount() async => null;

  @override
  Future<DriveAuthorization> authorize(
    String account, {
    required bool interactive,
  }) async {
    accounts.add(account);
    this.interactive.add(interactive);
    return results.removeAt(0);
  }

  @override
  Future<void> clearToken(String token) async => cleared.add(token);

  @override
  Future<void> forget(String account) async {}
}

void main() {
  Matcher fails(SyncFailureKind kind) => throwsA(
    isA<SyncTransportException>().having((e) => e.kind, 'kind', kind),
  );

  group('driveTokenSource', () {
    test('izin her zaman etkileşimsiz isteniyor', () async {
      final auth = _FakeDriveAuth([const DriveAuthorized('ya29.a')]);
      final token = driveTokenSource(auth, 'furkan@gmail.com');
      expect(await token(renew: false), 'ya29.a');
      expect(auth.interactive, [false]);
      expect(auth.accounts, ['furkan@gmail.com']);
      expect(auth.cleared, isEmpty);
    });

    test('yenilerken önce reddedilen izin atılıyor', () async {
      final auth = _FakeDriveAuth([
        const DriveAuthorized('ya29.a'),
        const DriveAuthorized('ya29.b'),
      ]);
      final token = driveTokenSource(auth, 'furkan@gmail.com');
      await token(renew: false);
      expect(await token(renew: true), 'ya29.b');
      expect(auth.cleared, ['ya29.a']);
      expect(auth.interactive, [false, false]);
    });

    test('sonuçlar hata türlerine eşleniyor', () async {
      final cases = {
        const DriveConsentRequired(): SyncFailureKind.consentRequired,
        const DriveAuthUnavailable(): SyncFailureKind.googleUnavailable,
        const DriveAuthCancelled(): SyncFailureKind.unauthorized,
        const DriveAuthFailed(): SyncFailureKind.unauthorized,
      };
      for (final MapEntry(key: result, value: kind) in cases.entries) {
        final token = driveTokenSource(_FakeDriveAuth([result]), 'a@b.c');
        await expectLater(token(renew: false), fails(kind), reason: '$result');
      }
    });
  });

  group('syncTransports', () {
    test('ayarın türüne göre taşıyıcı', () {
      final transports = syncTransports(_FakeDriveAuth([]));
      expect(
        transports(
          WebDavSyncSettings(
            folder: Uri.parse('https://bulut.example.com/KeyKey/'),
            username: 'ayse',
            appPassword: 'parola',
          ),
        ),
        isA<WebDavClient>(),
      );
      expect(
        transports(DriveSyncSettings(account: 'furkan@gmail.com')),
        isA<DriveClient>(),
      );
    });

    test('izin ekranı gerekirse eşitleme ekran açmadan consentRequired ile '
        'duruyor', () async {
      // Eşitleme kendiliğinden başlar (açılış, değişiklik, öne gelme);
      // Google'ın izin ekranı yalnızca kullanıcının dokunuşuyla açılır.
      final auth = _FakeDriveAuth([const DriveConsentRequired()]);
      final transport = syncTransports(auth)(
        DriveSyncSettings(account: 'furkan@gmail.com'),
      );
      await expectLater(
        transport.ensureFolder(),
        fails(SyncFailureKind.consentRequired),
      );
      expect(auth.interactive, [false]);
    });
  });
}
