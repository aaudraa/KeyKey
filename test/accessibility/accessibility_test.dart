import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/fluent_nav_pane.dart';
import 'package:keykey/core/network/pwned_passwords_client.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/authenticator/application/otp_import.dart';
import 'package:keykey/features/authenticator/data/import/import_result.dart';
import 'package:keykey/features/authenticator/data/otp_content.dart';
import 'package:keykey/features/authenticator/data/otp_parameters.dart';
import 'package:keykey/features/backup/data/import/login_import.dart';
import 'package:keykey/features/backup/presentation/restore_screen.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/sync/application/sync_controller.dart';
import 'package:keykey/features/sync/application/sync_merger.dart';
import 'package:keykey/features/sync/application/sync_service.dart';
import 'package:keykey/features/vault/application/breach_check.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/card_number.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/features/vault/presentation/password_report_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/detail_nav.dart';
import '../support/fake_range_source.dart';
import '../support/fake_sync_service.dart';
import '../support/fake_vault_service.dart';

/// Ana ekranları Flutter'ın erişilebilirlik kurallarıyla denetler: dokunma
/// hedefleri adlı ve yeterince büyük, metin kontrastı WCAG AA. Her ekran açık
/// ve koyu temada, normal ve %200 yazı boyutunda açılır; %200'de taşma
/// olursa Flutter hata verir ve test düşer.
void main() {
  late SodiumSumo sodium;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  final login = FakeLoginRepository.item(
    const LoginContent(
      name: 'Posta',
      username: 'ali@example.com',
      password: 'Ortak-Uzun-Parola-8xQ!',
      urls: ['https://mail.example.com'],
      notes: 'Not',
    ),
    id: 1,
  );
  final card = FakeRecordRepository.item(
    CardContent(
      name: 'Maaş kartı',
      number: '4111111111111111',
      expiry: CardExpiry(month: 12, year: 2099),
      folder: 'Cüzdan',
    ),
    id: 2,
  );
  final note = FakeRecordRepository.item(
    NoteContent(name: 'Ev Wi-Fi', text: 'ağ: Ev'),
    id: 3,
  );
  final otp = FakeOtpRepository.item(
    OtpContent(
      parameters: OtpParameters.totp(secret: utf8.encode('anahtar-1234567')),
      issuer: 'GitHub',
      account: 'ali@example.com',
    ),
    id: 1,
  );

  // Kasa açıkken gidilen ekranlar.
  final openRoutes = <String, (String, Object?)>{
    'kasa': (AppRoutes.vault, null),
    'yeni kayıt': (AppRoutes.vaultNew, null),
    'kayıt ayrıntısı': (AppRoutes.vaultItem(loginIdHex(login.id)), null),
    'kayıt düzenleme': (AppRoutes.vaultItemEdit(loginIdHex(login.id)), null),
    'parola raporu': (AppRoutes.vaultReport, null),
    'çöp kutusu': (AppRoutes.vaultTrash, null),
    'kart listesi': (AppRoutes.cards, null),
    'kart çöp kutusu': (AppRoutes.cardsTrash, null),
    'kart ayrıntısı': (AppRoutes.cardItem(loginIdHex(card.id)), null),
    'not listesi': (AppRoutes.notes, null),
    'not ayrıntısı': (AppRoutes.noteItem(loginIdHex(note.id)), null),
    '2FA': (AppRoutes.authenticator, null),
    'yeni 2FA': (AppRoutes.authenticatorNew, null),
    '2FA düzenleme': (
      AppRoutes.authenticatorItemEdit(loginIdHex(otp.id)),
      null,
    ),
    '2FA içe aktarma': (
      AppRoutes.authenticatorImport,
      ReadyImport(
        ImportBatch(
          accounts: [
            ImportedAccount(
              parameters: OtpParameters.totp(
                secret: utf8.encode('anahtar-1234567'),
              ),
              issuer: 'GitLab',
              account: 'ali@example.com',
            ),
          ],
          unsupported: 1,
        ),
      ),
    ),
    '2FA çöp kutusu': (AppRoutes.authenticatorTrash, null),
    'ayarlar': (AppRoutes.settings, null),
    'parola değiştirme': (AppRoutes.changePassword, null),
    'senkron kurulumu': (AppRoutes.sync, null),
    'parola içe aktarma': (
      AppRoutes.loginImport,
      const LoginExport(
        source: LoginExportSource.bitwardenJson,
        logins: [
          ImportedLogin(
            name: 'Forum',
            username: 'ali',
            password: 'deneme-Forum-3',
            urls: ['https://forum.example.com'],
          ),
        ],
        skipped: 1,
      ),
    ),
  };

  const variants = {
    'açık': (Brightness.light, 1.0),
    'koyu': (Brightness.dark, 1.0),
    'açık, %200 yazı': (Brightness.light, 2.0),
    'koyu, %200 yazı': (Brightness.dark, 2.0),
  };

  /// Geri sayım her kare yeni kare istediği için pumpAndSettle bitmeyebilir.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // Windows fareyle kullanılır: Fluent'in denetimleri 32 piksel, gezinme
  // satırları 36. Dokunmatik 48 kuralı yerine WCAG 2.5.8'in 24 pikseli.
  const desktopTapTargetGuideline = MinimumTapTargetGuideline(
    size: Size(24, 24),
    link: 'https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum',
  );

  Future<void> checkGuidelines(
    WidgetTester tester, {
    required String location,
    required double scale,
    bool desktop = false,
  }) async {
    final context = tester.element(find.byType(Scaffold).last);
    // Denetimin gerçekten istenen ekranda ve yazı boyutunda yapıldığı.
    expect(GoRouter.of(context).state.matchedLocation, location);
    expect(MediaQuery.textScalerOf(context).scale(10), 10 * scale);
    final handle = tester.ensureSemantics();
    await expectLater(
      tester,
      meetsGuideline(
        desktop ? desktopTapTargetGuideline : androidTapTargetGuideline,
      ),
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  }

  for (final MapEntry(key: variantName, value: (brightness, scale))
      in variants.entries) {
    group(variantName, () {
      Future<FakeVaultService> prepare(WidgetTester tester) async {
        tester.platformDispatcher
          ..platformBrightnessTestValue = brightness
          ..textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        // Telefon boyutu: 1080x2400, 2.625 yoğunluk.
        tester.view
          ..physicalSize = const Size(1080, 2400)
          ..devicePixelRatio = 2.625;
        addTearDown(tester.view.reset);
        return FakeVaultService(sodium);
      }

      for (final MapEntry(key: name, value: (route, extra))
          in openRoutes.entries) {
        testWidgets(name, (tester) async {
          final service = await prepare(tester);
          await pumpKeyKey(
            tester,
            status: VaultOpen(service.newSession()),
            service: service,
            logins: FakeLoginRepository(items: [login]),
            otps: FakeOtpRepository(items: [otp]),
            cards: FakeRecordRepository<CardContent>(items: [card]),
            notes: FakeRecordRepository<NoteContent>(items: [note]),
            clock: () =>
                DateTime.fromMillisecondsSinceEpoch(30000, isUtc: true),
          );
          GoRouter.of(tester.element(find.byType(Scaffold).first))
              .go(route, extra: extra);
          await settle(tester);
          await checkGuidelines(tester, location: route, scale: scale);
        });
      }

      Future<void> openAt(
        WidgetTester tester,
        String route, {
        AppSettings settings = AppSettings.defaults,
      }) async {
        final service = await prepare(tester);
        await pumpKeyKey(
          tester,
          status: VaultOpen(service.newSession()),
          service: service,
          logins: FakeLoginRepository(items: [login]),
          otps: FakeOtpRepository(items: [otp]),
          settings: FakeSettingsRepository(settings),
          clock: () => DateTime.fromMillisecondsSinceEpoch(30000, isUtc: true),
        );
        GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
        await settle(tester);
      }

      Finder reportScroll() => find
          .descendant(
            of: find.byType(PasswordReportScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      Future<void> openReportCheck(
        WidgetTester tester,
        FakeRangeSource source,
      ) async {
        final service = await prepare(tester);
        await pumpKeyKey(
          tester,
          status: VaultOpen(service.newSession()),
          service: service,
          logins: FakeLoginRepository(items: [login]),
          otps: FakeOtpRepository(items: [otp]),
          extraOverrides: [pwnedRangeSourceProvider.overrideWithValue(source)],
        );
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .go(AppRoutes.vaultReport);
        await settle(tester);
        await tester.scrollUntilVisible(
          find.text('İnternetten denetle'),
          200,
          scrollable: reportScroll(),
        );
        await tester.ensureVisible(find.text('İnternetten denetle'));
        await settle(tester);
        await tester.tap(find.text('İnternetten denetle'));
        await settle(tester);
      }

      testWidgets('senkron açıkken', (tester) async {
        final service = await prepare(tester);
        final sync = FakeSyncService()
          ..devices = const [
            SyncDevice(device: 'a1b2c3', name: 'SM-G780G', self: true),
            SyncDevice(device: 'd4e5f6', name: 'Pixel 8'),
          ]
          ..issues = const [ClockAhead('d4e5f6')];
        await pumpKeyKey(
          tester,
          status: VaultOpen(service.newSession()),
          service: service,
          settings: FakeSettingsRepository(
            AppSettings.defaults.withSync(
              WebDavSyncSettings(
                folder: Uri.parse('https://bulut.example.com/dav/'),
                username: 'ayse',
                appPassword: 'p',
              ),
            ),
          ),
          extraOverrides: [syncServiceProvider.overrideWithValue(sync)],
        );
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .go(AppRoutes.sync);
        await settle(tester);
        expect(find.text('Şimdi eşitle'), findsOneWidget);
        await checkGuidelines(tester, location: AppRoutes.sync, scale: scale);
      });

      testWidgets('senkron kurulumu, Windows, 320 dp', (tester) async {
        final service = await prepare(tester);
        // En dar pencere: 320 dp.
        tester.view.physicalSize = const Size(840, 2400);
        await pumpKeyKey(
          tester,
          status: VaultOpen(service.newSession()),
          service: service,
          extraOverrides: [
            platformCapabilitiesProvider.overrideWithValue(
              PlatformCapabilities.windows,
            ),
          ],
        );
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .go(AppRoutes.sync);
        await settle(tester);
        expect(find.textContaining('Tarayıcıda Google'), findsOneWidget);
        await checkGuidelines(
          tester,
          location: AppRoutes.sync,
          scale: scale,
          desktop: true,
        );
      });

      // Geniş pencere: gezinme rayı, liste ve ayrıntı yan yana.
      for (final (name, route) in [
        ('geniş pencere, kayıt seçilmemiş', AppRoutes.vault),
        (
          'geniş pencere, kayıt ayrıntısı',
          AppRoutes.vaultItem(loginIdHex(login.id)),
        ),
      ]) {
        testWidgets(name, (tester) async {
          final service = await prepare(tester);
          tester.view
            ..physicalSize = const Size(1280, 800)
            ..devicePixelRatio = 1;
          await pumpKeyKey(
            tester,
            status: VaultOpen(service.newSession()),
            service: service,
            logins: FakeLoginRepository(items: [login]),
            extraOverrides: [
              platformCapabilitiesProvider.overrideWithValue(
                PlatformCapabilities.windows,
              ),
            ],
          );
          GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
          await settle(tester);
          expect(find.byType(FluentNavPane), findsOneWidget);
          await checkGuidelines(
            tester,
            location: route,
            scale: scale,
            desktop: true,
          );
        });
      }

      testWidgets('başka kasaya katılma', (tester) async {
        final service = await prepare(tester);
        final restores = FakeRestoreService(sodium);
        final bytes = await tester.runAsync(
          () => restores.backupBytes(service.header),
        );
        await pumpKeyKey(
          tester,
          status: VaultOpen(service.newSession()),
          service: service,
        );
        GoRouter.of(tester.element(find.byType(Scaffold).first)).go(
          AppRoutes.syncJoin,
          extra: SyncRestoreRequest(
            file: restores.parse(Uint8List.fromList(bytes!)),
            sync: WebDavSyncSettings(
              folder: Uri.parse('https://bulut.example.com/dav/'),
              username: 'ayse',
              appPassword: 'p',
            ),
          ),
        );
        await settle(tester);
        expect(find.text('Kasaya katıl'), findsOneWidget);
        await checkGuidelines(
          tester,
          location: AppRoutes.syncJoin,
          scale: scale,
        );
      });

      testWidgets('parola raporu, sızıntı sonucu', (tester) async {
        final suffix = pwnedHash(login.content.password).substring(5);
        await openReportCheck(
          tester,
          FakeRangeSource((prefix) => '$suffix:1234\r\n'),
        );
        await tester.scrollUntilVisible(
          find.textContaining('kez görüldü'),
          200,
          scrollable: reportScroll(),
        );
        await tester.ensureVisible(find.textContaining('kez görüldü'));
        await settle(tester);
        await checkGuidelines(
          tester,
          location: AppRoutes.vaultReport,
          scale: scale,
        );
      });

      testWidgets('parola raporu, sızıntı denetlenemedi', (tester) async {
        await openReportCheck(
          tester,
          FakeRangeSource((prefix) => '<html></html>'),
        );
        expect(find.text('Yeniden dene'), findsOneWidget);
        await checkGuidelines(
          tester,
          location: AppRoutes.vaultReport,
          scale: scale,
        );
      });

      testWidgets('parola üretici', (tester) async {
        await openAt(tester, AppRoutes.vaultNew);
        await tester.tap(find.text('Üret'));
        await settle(tester);
        expect(find.text('Parola cümlesi'), findsOneWidget);
        await checkGuidelines(
          tester,
          location: AppRoutes.vaultNew,
          scale: scale,
        );
      });

      testWidgets('2FA kodları gizliyken', (tester) async {
        await openAt(
          tester,
          AppRoutes.authenticator,
          settings: AppSettings.requireAuth,
        );
        expect(find.text('Kodları göster'), findsOneWidget);
        await checkGuidelines(
          tester,
          location: AppRoutes.authenticator,
          scale: scale,
        );
      });

      testWidgets('kilit ekranı', (tester) async {
        final service = await prepare(tester);
        await pumpKeyKey(
          tester,
          status: VaultLocked(service.header),
          service: service,
        );
        await checkGuidelines(tester, location: AppRoutes.lock, scale: scale);
      });

      testWidgets('kurtarma', (tester) async {
        final service = await prepare(tester);
        await pumpKeyKey(
          tester,
          status: VaultLocked(service.header),
          service: service,
        );
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .go(AppRoutes.recovery);
        await tester.pumpAndSettle();
        await checkGuidelines(
          tester,
          location: AppRoutes.recovery,
          scale: scale,
        );
      });

      testWidgets('kurulum', (tester) async {
        final service = await prepare(tester);
        await pumpKeyKey(
          tester,
          status: const VaultNotSetUp(),
          service: service,
        );
        await skipIntro(tester);
        await checkGuidelines(tester, location: AppRoutes.setup, scale: scale);
      });

      testWidgets('tanıtım', (tester) async {
        final service = await prepare(tester);
        await pumpKeyKey(
          tester,
          status: const VaultNotSetUp(),
          service: service,
        );
        await checkGuidelines(tester, location: AppRoutes.intro, scale: scale);
      });

      testWidgets('yedekten kurulum', (tester) async {
        final service = await prepare(tester);
        final restores = FakeRestoreService(sodium);
        final backup = await tester.runAsync(
          () => restores.backupBytes(service.header),
        );
        await pumpKeyKey(
          tester,
          status: const VaultNotSetUp(),
          service: service,
          restores: restores,
        );
        GoRouter.of(tester.element(find.byType(Scaffold).first)).go(
          AppRoutes.restore,
          extra: restores.parse(Uint8List.fromList(backup!)),
        );
        await tester.pumpAndSettle();
        await checkGuidelines(
          tester,
          location: AppRoutes.restore,
          scale: scale,
        );
      });

      testWidgets('senkrondan kurulum', (tester) async {
        final service = await prepare(tester);
        await pumpKeyKey(
          tester,
          status: const VaultNotSetUp(),
          service: service,
          extraOverrides: [
            syncServiceProvider.overrideWithValue(FakeSyncService()),
          ],
        );
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .go(AppRoutes.syncSetup);
        await tester.pumpAndSettle();
        expect(find.text('Nereyle eşitlensin?'), findsOneWidget);
        await checkGuidelines(
          tester,
          location: AppRoutes.syncSetup,
          scale: scale,
        );
      });
    });
  }

  group('ekran okuyucu', () {
    Future<void> openAt(WidgetTester tester, String route) async {
      final service = FakeVaultService(sodium);
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: FakeLoginRepository(items: [login]),
        otps: FakeOtpRepository(items: [otp]),
        clock: () => DateTime.fromMillisecondsSinceEpoch(30000, isUtc: true),
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
      await settle(tester);
    }

    testWidgets('2FA kodu rakam rakam okunuyor, geri sayım ilerleme çubuğu '
        'değil', (tester) async {
      final handle = tester.ensureSemantics();
      await openAt(tester, AppRoutes.authenticator);

      final node = tester.getSemantics(find.textContaining('GitHub'));
      expect(
        node.label,
        matches(
          RegExp(r'^GitHub\nali@example.com\n(\d ){5}\d\n30 saniye kaldı$'),
        ),
      );
      expect(node.role, isNot(SemanticsRole.progressBar));
      expect(node.value, isEmpty);
      handle.dispose();
    });

    testWidgets('kayıt satırında baş harf okunmuyor', (tester) async {
      final handle = tester.ensureSemantics();
      await openAt(tester, AppRoutes.logins);

      expect(find.bySemanticsLabel('Posta\nali@example.com'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('gizli parola okunmuyor, gösterilince okunuyor', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openAt(tester, AppRoutes.vaultItem(loginIdHex(login.id)));

      expect(find.bySemanticsLabel('Parola\nGizli'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('•')), findsNothing);

      await showAboveDetailBar(tester, find.byTooltip('Göster'));
      await tester.tap(find.byTooltip('Göster'));
      await tester.pump();
      expect(
        find.bySemanticsLabel('Parola\nOrtak-Uzun-Parola-8xQ!'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
