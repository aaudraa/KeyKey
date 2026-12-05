import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/crypto/device_secret_cipher.dart';
import 'package:keykey/core/network/google_desktop_auth.dart';
import 'package:keykey/core/network/sync_transport.dart';
import 'package:keykey/core/platform/desktop_drive_auth.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Google'ın yerine: giriş ve yenileme sonuçları sırayla.
final class _FakeGoogle implements DesktopGoogleAuth {
  final grants = <DesktopGrant?>[];
  final signIns = <String?>[];
  final refreshed = <String>[];
  Exception? refreshError;
  Exception? signInError;
  int cancels = 0;

  /// Tarayıcıda giriş sürerken olanlar (örneğin kasanın kilitlenmesi).
  void Function()? duringSignIn;

  @override
  Future<DesktopGrant?> signIn({String? loginHint}) async {
    signIns.add(loginHint);
    duringSignIn?.call();
    final error = signInError;
    if (error != null) throw error;
    return grants.isEmpty ? null : grants.removeAt(0);
  }

  @override
  Future<DesktopAccessToken> refresh(String refreshToken) async {
    refreshed.add(refreshToken);
    final error = refreshError;
    if (error != null) throw error;
    return DesktopAccessToken(
      accessToken: 'erisim-$refreshToken',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
  }

  @override
  void cancel() => cancels++;
}

DesktopGrant _grant(String name) => DesktopGrant(
  refreshToken: 'yenileme-$name',
  accessToken: 'erisim-$name',
  expiresAt: DateTime.now().add(const Duration(hours: 1)),
);

void main() {
  late SodiumSumo sodium;
  late VaultDatabase database;
  late VaultStore store;
  late VaultSession session;
  late _FakeGoogle google;

  /// Erişim jetonunun hesabı; jeton adından.
  final emails = <String, String>{};

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    database = VaultDatabase(NativeDatabase.memory());
    store = VaultStore(database);
    session = FakeVaultService(sodium).newSession();
    google = _FakeGoogle();
    emails
      ..clear()
      ..['erisim-a'] = 'furkan@gmail.com'
      ..['erisim-yenileme-a'] = 'furkan@gmail.com'
      ..['erisim-b'] = 'baska@gmail.com';
  });

  tearDown(() async {
    session.dispose();
    await database.close();
  });

  DesktopDriveAuth build({bool configured = true, bool open = true}) =>
      DesktopDriveAuth(
        store: store,
        sodium: sodium,
        session: () => open ? session : null,
        google: configured ? google : null,
        accountEmail: (token) async =>
            emails[token] ??
            (throw const SyncTransportException(SyncFailureKind.unauthorized)),
      );

  Future<String?> storedToken() async {
    final blob = await store.readDeviceSecret(VaultStore.driveRefreshToken);
    if (blob == null) return null;
    final cipher = DeviceSecretCipher(
      sodium,
      session.vaultKey,
      session.header.vaultId,
    );
    try {
      final plain = cipher.decrypt(VaultStore.driveRefreshToken, blob);
      return plain == null ? null : utf8.decode(plain);
    } finally {
      cipher.dispose();
    }
  }

  test('istemci kimliği olmayan derlemede Drive yok', () async {
    expect(await build(configured: false).isAvailable(), isFalse);
    expect(await build().isAvailable(), isTrue);
  });

  test(
    'hesap seçilip izin verilince yenileme jetonu şifreli saklanıyor',
    () async {
      google.grants.add(_grant('a'));
      final auth = build();

      expect(await auth.chooseAccount(), 'furkan@gmail.com');
      expect(google.signIns, [null]);
      // İzin "Bağlan" onaylanana kadar yalnızca bellekte.
      expect(await storedToken(), isNull);

      final result = await auth.authorize(
        'furkan@gmail.com',
        interactive: true,
      );
      expect(result, isA<DriveAuthorized>());
      expect((result as DriveAuthorized).token, 'erisim-a');
      expect(google.signIns, hasLength(1), reason: 'ikinci kez tarayıcı yok');

      final raw = await store.readDeviceSecret(VaultStore.driveRefreshToken);
      expect(
        utf8.decode(raw!, allowMalformed: true),
        isNot(contains('yenileme-a')),
      );
      expect(await storedToken(), contains('yenileme-a'));
    },
  );

  test(
    'yeniden açılınca tarayıcısız, yenileme jetonuyla eşitleniyor',
    () async {
      google.grants.add(_grant('a'));
      final first = build();
      await first.chooseAccount();
      await first.authorize('furkan@gmail.com', interactive: true);

      final second = build();
      final result = await second.authorize(
        'Furkan@Gmail.com',
        interactive: false,
      );
      expect((result as DriveAuthorized).token, 'erisim-yenileme-a');
      expect(google.refreshed, ['yenileme-a']);
      expect(google.signIns, hasLength(1));

      // Süresi dolmamış erişim jetonu yeniden kullanılır; Drive reddederse
      // atılır ve yenisi alınır.
      await second.authorize('furkan@gmail.com', interactive: false);
      expect(google.refreshed, hasLength(1));
      await second.clearToken('erisim-yenileme-a');
      await second.authorize('furkan@gmail.com', interactive: false);
      expect(google.refreshed, hasLength(2));
    },
  );

  // Başka kasaya katılmak (ya da geri yükleyip değiştirmek) cihaz sırlarını
  // siler ve kasa anahtarını değiştirir. İzin bellekteyken yeni anahtarla
  // yeniden saklanmalı; yoksa erişim jetonu bitince yeniden giriş gerekirdi.
  test('kasa değişince izin yeni kasanın anahtarıyla saklanıyor', () async {
    google.grants.add(_grant('a'));
    final first = session;
    final auth = DesktopDriveAuth(
      store: store,
      sodium: sodium,
      session: () => session,
      google: google,
      accountEmail: (token) async => emails[token]!,
    );
    await auth.chooseAccount();
    await auth.authorize('furkan@gmail.com', interactive: true);

    await store.deleteDeviceSecret(VaultStore.driveRefreshToken);
    session = FakeVaultService(sodium).newSession();
    first.dispose();
    await auth.authorize('furkan@gmail.com', interactive: false);
    expect(await storedToken(), contains('yenileme-a'));

    // Erişim jetonu bitti: tarayıcısız yenileniyor.
    await auth.clearToken('erisim-a');
    final result = await auth.authorize('furkan@gmail.com', interactive: false);
    expect(result, isA<DriveAuthorized>());
    expect(google.signIns, hasLength(1));
  });

  test('Google jetonu reddederse jeton siliniyor, otomatik eşitleme '
      'tarayıcı açmıyor', () async {
    google.grants.add(_grant('a'));
    final auth = build();
    await auth.chooseAccount();
    await auth.authorize('furkan@gmail.com', interactive: true);

    google.refreshError = const DesktopAuthRevoked();
    final later = build();
    final result = await later.authorize(
      'furkan@gmail.com',
      interactive: false,
    );
    expect(result, isA<DriveConsentRequired>());
    expect(google.signIns, hasLength(1));
    expect(await store.readDeviceSecret(VaultStore.driveRefreshToken), isNull);
  });

  test('Yeniden bağlan kayıtlı hesabı önererek tarayıcıyı açıyor', () async {
    google.grants.add(_grant('a'));
    final result = await build().authorize(
      'furkan@gmail.com',
      interactive: true,
    );
    expect(result, isA<DriveAuthorized>());
    expect(google.signIns, ['furkan@gmail.com']);
    expect(await storedToken(), contains('yenileme-a'));
  });

  test('tarayıcıda başka hesap seçilirse izin saklanmıyor', () async {
    google.grants.add(_grant('b'));
    final result = await build().authorize(
      'furkan@gmail.com',
      interactive: true,
    );
    expect(result, isA<DriveAuthFailed>());
    expect(await store.readDeviceSecret(VaultStore.driveRefreshToken), isNull);
  });

  test('başka hesabın saklı jetonu kullanılmıyor', () async {
    google.grants.add(_grant('a'));
    final auth = build();
    await auth.chooseAccount();
    await auth.authorize('furkan@gmail.com', interactive: true);

    final result = await build().authorize(
      'baska@gmail.com',
      interactive: false,
    );
    expect(result, isA<DriveConsentRequired>());
    expect(google.refreshed, isEmpty);
  });

  test('tarayıcıdan vazgeçilirse vazgeçildi', () async {
    expect(await build().chooseAccount(), isNull);
    final result = await build().authorize(
      'furkan@gmail.com',
      interactive: true,
    );
    expect(result, isA<DriveAuthCancelled>());
  });

  test('ağ yoksa çevrimdışı hatası, jeton silinmiyor', () async {
    google.grants.add(_grant('a'));
    final auth = build();
    await auth.chooseAccount();
    await auth.authorize('furkan@gmail.com', interactive: true);

    google.refreshError = const SyncTransportException(SyncFailureKind.offline);
    await expectLater(
      build().authorize('furkan@gmail.com', interactive: false),
      throwsA(isA<SyncTransportException>()),
    );
    expect(await storedToken(), contains('yenileme-a'));
  });

  group('tarayıcıdayken kasa kilitlenirse', () {
    late VaultSession? current;

    DesktopDriveAuth buildLocking() {
      current = FakeVaultService(sodium).newSession();
      google.duringSignIn = () {
        current!.dispose();
        current = null;
      };
      return DesktopDriveAuth(
        store: store,
        sodium: sodium,
        session: () => current,
        google: google,
        accountEmail: (token) async => emails[token]!,
      );
    }

    test('yeniden bağlanmada izin yazılmıyor, hata fırlamıyor', () async {
      google.grants.add(_grant('a'));
      final result = await buildLocking().authorize(
        'furkan@gmail.com',
        interactive: true,
      );
      expect(result, isA<DriveAuthFailed>());
      expect(
        await store.readDeviceSecret(VaultStore.driveRefreshToken),
        isNull,
      );
    });

    test('hesap seçiminde alınan izin bellekte bekletilmiyor', () async {
      google.grants.addAll([_grant('a'), _grant('a')]);
      final auth = buildLocking();
      expect(await auth.chooseAccount(), isNull);

      // Kasa yeniden açılınca eski izin kullanılmaz, giriş yeniden istenir.
      google.duringSignIn = null;
      current = FakeVaultService(sodium).newSession();
      addTearDown(() => current?.dispose());
      await auth.authorize('furkan@gmail.com', interactive: true);
      expect(google.signIns, hasLength(2));
    });
  });

  group('kasası olmayan bilgisayarda Senkrondan kur', () {
    // Kurulum ekranında kasa yok; kasa senkron dosyasından kurulunca açılır.
    VaultSession? current;
    DesktopDriveAuth buildSetup() => DesktopDriveAuth(
      store: store,
      sodium: sodium,
      session: () => current,
      google: google,
      accountEmail: (token) async => emails[token]!,
    );

    setUp(() => current = null);

    test('izin alınıyor, klasör kasa yokken okunabiliyor', () async {
      google.grants.add(_grant('a'));
      final auth = buildSetup();

      expect(await auth.chooseAccount(), 'furkan@gmail.com');
      final first = await auth.authorize('furkan@gmail.com', interactive: true);
      expect((first as DriveAuthorized).token, 'erisim-a');
      // Klasör denetimi ve indirme etkileşimsiz izin ister.
      final again = await auth.authorize(
        'furkan@gmail.com',
        interactive: false,
      );
      expect((again as DriveAuthorized).token, 'erisim-a');
      expect(google.signIns, hasLength(1));
      expect(
        await store.readDeviceSecret(VaultStore.driveRefreshToken),
        isNull,
        reason: 'kasa yokken diske bir şey yazılmıyor',
      );
    });

    test('kasa kurulunca ilk eşitlemede jeton şifreli saklanıyor', () async {
      google.grants.add(_grant('a'));
      final auth = buildSetup();
      await auth.chooseAccount();
      await auth.authorize('furkan@gmail.com', interactive: true);

      current = session;
      final result = await auth.authorize(
        'furkan@gmail.com',
        interactive: false,
      );
      expect((result as DriveAuthorized).token, 'erisim-a');
      expect(await storedToken(), contains('yenileme-a'));
      expect(google.signIns, hasLength(1));
    });

    test('başka hesap için bellekteki izin kullanılmıyor', () async {
      google.grants.add(_grant('a'));
      final auth = buildSetup();
      await auth.chooseAccount();
      await auth.authorize('furkan@gmail.com', interactive: true);

      final result = await auth.authorize(
        'baska@gmail.com',
        interactive: false,
      );
      expect(result, isA<DriveAuthFailed>());
    });

    test('senkron kapatılınca bellekteki izin de gidiyor', () async {
      google.grants.add(_grant('a'));
      final auth = buildSetup();
      await auth.chooseAccount();
      await auth.authorize('furkan@gmail.com', interactive: true);
      await auth.forget('furkan@gmail.com');

      current = session;
      final result = await auth.authorize(
        'furkan@gmail.com',
        interactive: false,
      );
      expect(result, isA<DriveConsentRequired>());
    });
  });

  test('Google kodu reddederse (invalid_grant) izin alınamadı', () async {
    google.signInError = const DesktopAuthRevoked();
    await expectLater(
      build().chooseAccount(),
      throwsA(
        isA<SyncTransportException>().having(
          (e) => e.kind,
          'kind',
          SyncFailureKind.unauthorized,
        ),
      ),
    );
  });

  test('kasa kilitliyken izin verilmiyor', () async {
    final result = await build(open: false)
        .authorize('furkan@gmail.com', interactive: false);
    expect(result, isA<DriveAuthFailed>());
  });

  test('senkron kapatılınca jeton bu cihazda siliniyor', () async {
    google.grants.add(_grant('a'));
    final auth = build();
    await auth.chooseAccount();
    await auth.authorize('furkan@gmail.com', interactive: true);

    await auth.forget('furkan@gmail.com');
    expect(await store.readDeviceSecret(VaultStore.driveRefreshToken), isNull);
    final result = await auth.authorize('furkan@gmail.com', interactive: false);
    expect(result, isA<DriveConsentRequired>());
  });
}
