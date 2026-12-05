import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Kotlin tarafının yerine: son çağrıyı kaydeder, verilen sonucu döner.
class _FakeApi implements DriveAuthApi {
  bool available = true;
  String? chosen;
  DriveAuthResult result = DriveAuthResult(status: DriveAuthStatus.failed);
  Exception? error;

  String? askedAccount;
  bool? askedInteractive;
  String? cleared;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<String?> chooseAccount() async {
    if (error case final e?) throw e;
    return chosen;
  }

  @override
  Future<DriveAuthResult> authorize(String account, bool interactive) async {
    askedAccount = account;
    askedInteractive = interactive;
    if (error case final e?) throw e;
    return result;
  }

  @override
  Future<void> clearToken(String token) async {
    if (error case final e?) throw e;
    cleared = token;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeApi api;
  late PigeonDriveAuth auth;

  setUp(() {
    api = _FakeApi();
    auth = PigeonDriveAuth(api);
  });

  test('isAvailable köprünün yanıtı', () async {
    expect(await auth.isAvailable(), isTrue);
    api.available = false;
    expect(await auth.isAvailable(), isFalse);
  });

  group('chooseAccount', () {
    test('seçilen hesabı döner, vazgeçilirse null', () async {
      api.chosen = 'furkan@gmail.com';
      expect(await auth.chooseAccount(), 'furkan@gmail.com');
      api.chosen = null;
      expect(await auth.chooseAccount(), isNull);
    });

    test('boş hesap ve köprü hatası null', () async {
      api.chosen = '  ';
      expect(await auth.chooseAccount(), isNull);
      api.error = PlatformException(code: 'x');
      expect(await auth.chooseAccount(), isNull);
    });
  });

  group('authorize', () {
    test('ok izinle DriveAuthorized', () async {
      api.result = DriveAuthResult(status: DriveAuthStatus.ok, token: 'ya29.x');
      final result = await auth.authorize(
        'furkan@gmail.com',
        interactive: true,
      );
      expect(result, isA<DriveAuthorized>());
      expect((result as DriveAuthorized).token, 'ya29.x');
      expect(api.askedAccount, 'furkan@gmail.com');
      expect(api.askedInteractive, isTrue);
    });

    test('her durum kendi sonucuna eşleniyor', () async {
      final cases = {
        DriveAuthStatus.consentRequired: isA<DriveConsentRequired>(),
        DriveAuthStatus.cancelled: isA<DriveAuthCancelled>(),
        DriveAuthStatus.unavailable: isA<DriveAuthUnavailable>(),
        DriveAuthStatus.failed: isA<DriveAuthFailed>(),
      };
      for (final MapEntry(key: status, value: matcher) in cases.entries) {
        api.result = DriveAuthResult(status: status);
        expect(
          await auth.authorize('a@b.c', interactive: false),
          matcher,
          reason: '$status',
        );
        expect(api.askedInteractive, isFalse);
      }
    });

    test('ok ama izin boşsa başarısız', () async {
      for (final token in [null, '']) {
        api.result = DriveAuthResult(status: DriveAuthStatus.ok, token: token);
        expect(
          await auth.authorize('a@b.c', interactive: false),
          isA<DriveAuthFailed>(),
          reason: '$token',
        );
      }
    });

    test('köprü hatası başarısız', () async {
      api.error = PlatformException(code: 'x');
      expect(
        await auth.authorize('a@b.c', interactive: true),
        isA<DriveAuthFailed>(),
      );
    });

    test('izin metne dökülmüyor', () {
      const authorized = DriveAuthorized('ya29.gizli');
      expect('$authorized', isNot(contains('ya29.gizli')));
    });
  });

  test('clearToken izni köprüye verir, hatayı yutar', () async {
    await auth.clearToken('ya29.x');
    expect(api.cleared, 'ya29.x');
    api.error = PlatformException(code: 'x');
    await auth.clearToken('ya29.y');
  });

  test('izni yazan Pigeon sonucu yalnızca köprüde kullanılıyor', () {
    // Üretilen DriveAuthResult.toString() izni yazar; bir hata ayıklama
    // satırı onu günlüğe düşürmesin diye köprünün dışına çıkmaz.
    const allowed = {
      'lib/core/platform/drive_auth.dart',
      'lib/core/platform/platform_api.g.dart',
    };
    final users = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          if (file.readAsStringSync().contains('DriveAuthResult'))
            file.path.split(Platform.pathSeparator).join('/'),
    ];
    expect(users.where((path) => !allowed.contains(path)), isEmpty);
  });
}
