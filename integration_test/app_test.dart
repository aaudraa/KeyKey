import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keykey/app/app.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_motion.dart';
import 'package:keykey/features/authenticator/application/otps_controller.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/settings/application/settings_controller.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/application/records_controller.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:sodium/sodium_sumo.dart';

import '../test/support/fake_vault_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late SodiumSumo sharedSodium;

  setUpAll(() async {
    sharedSodium = await SodiumSumoInit.init();
  });

  /// Kasası açık uygulama. Kasa akışı `vault_flow_test.dart` içinde.
  Widget openApp() {
    final service = FakeVaultService(sharedSodium);
    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        ambientMotionProvider.overrideWithValue(false),
        vaultServiceProvider.overrideWithValue(service),
        loginRepositoryFactoryProvider.overrideWithValue(
          (_) => FakeLoginRepository(),
        ),
        cardRepositoryFactoryProvider.overrideWithValue(
          (_) => FakeRecordRepository<CardContent>(),
        ),
        noteRepositoryFactoryProvider.overrideWithValue(
          (_) => FakeRecordRepository<NoteContent>(),
        ),
        otpRepositoryFactoryProvider.overrideWithValue(
          (_) => FakeOtpRepository(),
        ),
        settingsRepositoryFactoryProvider.overrideWithValue(
          (_) => FakeSettingsRepository(),
        ),
        initialVaultStatusProvider.overrideWithValue(
          VaultOpen(service.newSession()),
        ),
      ],
      child: const KeyKeyApp(),
    );
  }

  /// Alt menüdeki simge; ekranların kendi simgeleriyle karışmasın.
  Finder inNav(IconData icon) => find.descendant(
    of: find.byType(GlassNavBar),
    matching: find.byIcon(icon),
  );

  testWidgets('uygulama açılıyor ve ekranlar arasında geçiliyor', (
    tester,
  ) async {
    await tester.pumpWidget(openApp());
    await tester.pumpAndSettle();
    // Açılışta Ana sayfa seçili; sekmeler sırayla.
    expect(inNav(Icons.home_rounded), findsOneWidget);

    await tester.tap(inNav(Icons.wallet_outlined));
    await tester.pumpAndSettle();
    expect(inNav(Icons.wallet_rounded), findsOneWidget);

    await tester.tap(inNav(Icons.shield_outlined));
    await tester.pumpAndSettle();
    expect(inNav(Icons.shield_rounded), findsOneWidget);

    await tester.tap(inNav(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(inNav(Icons.settings_rounded), findsOneWidget);
  });

  testWidgets('tema sistem ayarını izliyor', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpWidget(openApp());
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(GlassNavBar));
      expect(Theme.of(context).brightness, brightness);
    }
  });

  testWidgets('dil cihaz diline göre seçiliyor', (tester) async {
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    const cases = [
      (Locale('tr', 'TR'), 'Ayarlar'),
      (Locale('en', 'US'), 'Settings'),
      (Locale('de', 'DE'), 'Settings'),
    ];
    for (final (locale, label) in cases) {
      tester.platformDispatcher.localesTestValue = [locale];
      await tester.pumpWidget(openApp());
      await tester.pumpAndSettle();

      // Menüde yazı yok; sekme adı ekran okuyucu etiketinde.
      expect(find.bySemanticsLabel(RegExp('^$label\n')), findsOneWidget);
    }
  });

  testWidgets('libsodium bu Android sürümünde çalışıyor', (tester) async {
    final sodium = await SodiumSumoInit.init();
    final salt = sodium.randombytes.buf(sodium.crypto.pwhash.saltBytes);
    final password = Int8List.fromList(utf8.encode('deneme-parolasi'));

    final key = await sodium.runIsolated(
      (_, _) => sodium.crypto.pwhash.callRaw(
        outLen: 32,
        password: password,
        salt: salt,
        opsLimit: 3,
        memLimit: 64 * 1024 * 1024,
        alg: CryptoPwhashAlgorithm.argon2id13,
      ),
    );
    addTearDown(key.dispose);

    final aead = sodium.crypto.aeadXChaCha20Poly1305IETF;
    final nonce = sodium.randombytes.buf(aead.nonceBytes);
    final message = Uint8List.fromList(utf8.encode('gizli kayıt'));
    final cipherText = aead.encrypt(message: message, nonce: nonce, key: key);

    expect(
      aead.decrypt(cipherText: cipherText, nonce: nonce, key: key),
      message,
    );
  });
}
