import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/browser_link.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/authenticator/application/otp_generator.dart';
import 'package:keykey/features/authenticator/data/otp_content.dart';
import 'package:keykey/features/authenticator/data/otp_parameters.dart';
import 'package:keykey/features/autofill/application/autofill_matches.dart';
import 'package:keykey/features/autofill/domain/public_suffix_list.dart';
import 'package:keykey/features/autofill/presentation/quick_fill_overlay.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../../support/fake_browser_api.dart';
import '../../../support/fake_desktop_api.dart';
import '../../../support/fake_vault_service.dart';

LoginItem item(int id, String name, {String username = 'furkan'}) =>
    FakeLoginRepository.item(
      LoginContent(name: name, username: username, password: 'parola-$name'),
      id: id,
    );

final now = DateTime.utc(2026, 12, 7, 12);
final totp = OtpParameters.totp(secret: utf8.encode('steam-anahtari'));

void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;
  late FakeDesktopApi api;
  late DesktopBridge bridge;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    service = FakeVaultService(sodium);
    api = FakeDesktopApi();
    bridge = DesktopBridge(api, listen: false);
  });

  Future<void> open(
    WidgetTester tester, {
    required VaultStatus status,
    FakeOtpRepository? otps,
    AppSettings settings = AppSettings.defaults,
    bool focusKnown = true,
    QuickFillField field = QuickFillField.unknown,
  }) async {
    await pumpKeyKey(
      tester,
      status: status,
      service: service,
      otps: otps,
      settings: FakeSettingsRepository(settings),
      clock: () => now,
      logins: FakeLoginRepository(
        items: [
          item(1, 'Discord'),
          item(2, 'Steam', username: 'steamci'),
        ],
      ),
      extraOverrides: [desktopBridgeProvider.overrideWithValue(bridge)],
    );
    bridge.onHotkey(
      QuickFillTargetInfo(
        exeName: 'steam.exe',
        title: 'Steam',
        focusKnown: focusKnown,
        field: field,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Enter ilk öneriyi kullanıcı adı ve parolayla doldurur', (
    tester,
  ) async {
    await open(tester, status: VaultOpen(service.newSession()));
    expect(find.text('Doldur: Steam'), findsOneWidget);
    expect(find.text('Önerilen'), findsOneWidget);
    expect(find.textContaining('adres çubuğuna'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(api.typed.single.username, 'steamci');
    expect(api.typed.single.password, 'parola-Steam');
    expect(api.typed.single.steps, hasLength(3));
  });

  testWidgets('ok tuşu seçimi değiştirir, Alt+P yalnızca parolayı yazar', (
    tester,
  ) async {
    await open(tester, status: VaultOpen(service.newSession()));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(api.typed.single.password, 'parola-Discord');
    expect(api.typed.single.steps, [QuickFillStep.password]);
  });

  testWidgets('arama listeyi süzer', (tester) async {
    await open(tester, status: VaultOpen(service.newSession()));
    Finder inPanel(Finder f) =>
        find.descendant(of: find.byKey(quickFillPanelKey), matching: f);
    await tester.enterText(inPanel(find.byType(EditableText)), 'disc');
    await tester.pump();
    expect(inPanel(find.text('Discord')), findsOneWidget);
    expect(inPanel(find.text('Steam')), findsNothing);
  });

  testWidgets('Esc hiçbir şey yazmadan kapatır', (tester) async {
    await open(tester, status: VaultOpen(service.newSession()));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(api.typed, isEmpty);
    expect(api.calls.last, 'exitQuickFill');
    expect(find.text('Doldur: Steam'), findsNothing);
  });

  testWidgets('kasa kilitliyken seçim yok, kilit ekranı görünür', (
    tester,
  ) async {
    await open(tester, status: VaultLocked(service.header));
    expect(find.text('Doldur: Steam'), findsNothing);
    expect(api.calls, contains('enterQuickFill'));
  });

  testWidgets('kutu görünmüyorsa yazmaz, kutuya tıklamayı söyler', (
    tester,
  ) async {
    await open(
      tester,
      status: VaultOpen(service.newSession()),
      focusKnown: false,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(api.typed, isEmpty);
    expect(find.textContaining('Ctrl+Shift+L kısayoluna'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ctrl+Shift+L kısayoluna'), findsNothing);
    expect(api.calls.last, 'exitQuickFill');
  });

  testWidgets(
    'parola kutusunda Enter "Parola" der ve yalnızca parolayı yazar',
    (tester) async {
      await open(
        tester,
        status: VaultOpen(service.newSession()),
        field: QuickFillField.password,
      );
      expect(find.text('Parola  ↵'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(api.typed.single.steps, [QuickFillStep.password]);
    },
  );

  testWidgets('yazılamazsa neden gösterilir', (tester) async {
    api.typeResult = TypeResult.elevated;
    await open(tester, status: VaultOpen(service.newSession()));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.textContaining('yönetici olarak'), findsOneWidget);
  });

  testWidgets('Alt+K kayda bağlı 2FA kodunu yazar', (tester) async {
    await open(
      tester,
      status: VaultOpen(service.newSession()),
      otps: FakeOtpRepository(
        items: [
          FakeOtpRepository.item(
            OtpContent(parameters: totp, loginId: item(2, 'Steam').id),
            id: 9,
          ),
        ],
      ),
    );
    expect(find.textContaining('2FA kodu'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(api.typed.single.steps, [QuickFillStep.text]);
    expect(api.typed.single.text, OtpGenerator.codeFor(totp, now));
  });

  testWidgets('bağlı 2FA yoksa Alt+K düğmesi yok ve bir şey yazmaz', (
    tester,
  ) async {
    await open(tester, status: VaultOpen(service.newSession()));
    expect(find.textContaining('2FA kodu'), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(api.typed, isEmpty);
  });

  testWidgets('ek onay açıksa Alt+K önce kimlik onayı ister', (tester) async {
    await open(
      tester,
      status: VaultOpen(service.newSession()),
      settings: AppSettings.defaults.copyWith(otpRequireAuth: true),
      otps: FakeOtpRepository(
        items: [
          FakeOtpRepository.item(
            OtpContent(parameters: totp, loginId: item(2, 'Steam').id),
            id: 9,
          ),
        ],
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(find.text('2FA kodlarını göster'), findsOneWidget);
    expect(api.typed, isEmpty);
  });

  testWidgets('açılışta bildirim alanı metinleri ve kısayol verilir', (
    tester,
  ) async {
    await open(tester, status: VaultOpen(service.newSession()));
    expect(api.calls, containsAll(['setTrayTexts', 'registerHotkey(6,76)']));
  });

  group('Zen eklentisiyle', () {
    late PublicSuffixList psl;
    late FakeBrowserApi browser;
    late BrowserLink link;

    setUpAll(() {
      psl = PublicSuffixList.parse(
        File(publicSuffixListPath).readAsStringSync(),
      );
    });

    /// "Başka bir kayıt seç": seçim penceresi github.com için açılır.
    Future<void> openForSite(WidgetTester tester, String origin) async {
      browser = FakeBrowserApi();
      link = BrowserLink(browser, listen: false);
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        clock: () => now,
        logins: FakeLoginRepository(
          items: [
            FakeLoginRepository.item(
              const LoginContent(
                name: 'GitHub',
                username: 'furkan',
                password: 'parola-GitHub',
                urls: ['https://github.com'],
              ),
              id: 1,
            ),
            item(2, 'Steam', username: 'steamci'),
          ],
        ),
        extraOverrides: [
          desktopBridgeProvider.overrideWithValue(bridge),
          browserLinkProvider.overrideWithValue(link),
          publicSuffixListProvider.overrideWith((ref) => psl),
        ],
      );
      link
        ..onConnection(1, true)
        ..onMessage(
          1,
          jsonEncode({
            'v': 1,
            'type': 'choose',
            'origin': origin,
            'tabId': 3,
            'frameId': 0,
            'field': 'usernameAndPassword',
          }),
        );
      await tester.pumpAndSettle();
    }

    Future<Map<String, Object?>?> answerFill(WidgetTester tester) async {
      await tester.pumpAndSettle();
      final fillNow = browser.sent
          .map((s) => s.$2)
          .where((m) => m['type'] == 'fillNow')
          .lastOrNull;
      if (fillNow != null) {
        link.onMessage(
          1,
          jsonEncode({
            'v': 1,
            'id': fillNow['id'],
            'type': 'filled',
            'result': 'ok',
          }),
        );
        await tester.pumpAndSettle();
      }
      return fillNow;
    }

    testWidgets('başlıkta site, tahmin uyarısı yok, eşleşen kayıt doğrudan', (
      tester,
    ) async {
      await openForSite(tester, 'https://github.com');
      expect(find.text('Doldur: github.com'), findsOneWidget);
      expect(find.text('https://github.com'), findsOneWidget);
      expect(find.textContaining('adres çubuğuna'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      final fillNow = await answerFill(tester);
      expect(fillNow?['password'], 'parola-GitHub');
      expect(api.typed, isEmpty);
    });

    testWidgets('bu siteye ait olmayan kayıt önce uyarı ve onay ister', (
      tester,
    ) async {
      await openForSite(tester, 'https://github.com');
      await tester.enterText(
        find.descendant(
          of: find.byKey(quickFillPanelKey),
          matching: find.byType(EditableText),
        ),
        'steam',
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Bu kayıt bu siteye ait değil'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      expect(await answerFill(tester), isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yine de doldur'));
      final fillNow = await answerFill(tester);
      expect(fillNow?['password'], 'parola-Steam');
    });

    testWidgets('şifresiz sayfada eşleşen kayıt için de onay', (tester) async {
      await openForSite(tester, 'http://github.com');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Bağlantı şifresiz'), findsOneWidget);
      expect(find.text('Bu kayıt bu siteye ait değil'), findsNothing);
      await tester.tap(find.text('Vazgeç'));
      expect(await answerFill(tester), isNull);
    });
  });
}
