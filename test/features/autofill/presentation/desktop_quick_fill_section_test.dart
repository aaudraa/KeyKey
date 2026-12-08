import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/core/platform/browser_link.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/desktop_settings.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../../support/fake_browser_api.dart';
import '../../../support/fake_desktop_api.dart';
import '../../../support/fake_vault_service.dart';

/// Ayarlar → Otomatik doldurma (Windows): resources/docs/masaustu-doldurma.md,
/// "Ayarlar → Otomatik doldurma (Windows)".
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;
  late FakeDesktopApi api;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    service = FakeVaultService(sodium);
    api = FakeDesktopApi();
  });

  Future<ProviderContainer> open(
    WidgetTester tester, {
    PlatformCapabilities capabilities = PlatformCapabilities.windows,
    BrowserLink? browser,
  }) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      location: AppRoutes.settings,
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(capabilities),
        if (capabilities.quickFill)
          desktopBridgeProvider.overrideWithValue(
            DesktopBridge(api, listen: false),
          ),
        if (browser != null) browserLinkProvider.overrideWithValue(browser),
      ],
    );
    return ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp).first),
    );
  }

  DesktopSettings settingsOf(ProviderContainer container) =>
      container.read(desktopSettingsProvider).requireValue;

  Future<void> press(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
    for (final key in keys) {
      await tester.sendKeyDownEvent(key);
    }
    for (final key in keys.reversed) {
      await tester.sendKeyUpEvent(key);
    }
    await tester.pumpAndSettle();
  }

  testWidgets("Windows'ta bölüm görünür", (tester) async {
    await open(tester);
    expect(find.text('Kısayolla doldurma'), findsOneWidget);
    expect(find.text('Ctrl+Shift+L'), findsOneWidget);
    expect(find.text('Windows açılınca başlat'), findsOneWidget);
  });

  testWidgets(
    'otomatik kilit: varsayılan "gizlenince", süre seçilince arka plan '
    'ayarı gizlenir',
    (tester) async {
      final container = await open(tester);
      expect(find.text('Otomatik kilit'), findsOneWidget);
      expect(find.text('KeyKey gizlenince'), findsOneWidget);
      expect(find.text('Arka planda kilitlenme'), findsOneWidget);
      await tester.tap(find.text('Otomatik kilit'));
      await tester.pumpAndSettle();
      // Seçenekler: önerilen ilk sırada, süreler kısadan uzuna.
      expect(find.text('KeyKey gizlenince (önerilen)'), findsOneWidget);
      await tester.tap(find.text('Gizlendikten 15 dakika sonra'));
      await tester.pumpAndSettle();
      expect(settingsOf(container).lock, DesktopLock.idle15);
      expect(find.text('15 dk sonra'), findsOneWidget);
      expect(find.text('Arka planda kilitlenme'), findsNothing);
    },
  );

  testWidgets('otomatik kilidin (i) düğmesi iki seçeneği anlatır', (
    tester,
  ) async {
    await open(tester);
    final row = find.widgetWithText(ListTile, 'Otomatik kilit');
    await tester.tap(
      find.descendant(of: row, matching: find.byIcon(Icons.info_outline)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Ctrl+Shift+L ile'), findsOneWidget);
    expect(
      find.textContaining('bilgisayarı kullanıyor olsan da'),
      findsOneWidget,
    );
  });

  testWidgets("Android'de bölüm yok", (tester) async {
    await open(tester, capabilities: PlatformCapabilities.android);
    expect(find.text('Kısayolla doldurma'), findsNothing);
    expect(find.text('Otomatik kilit'), findsNothing);
  });

  testWidgets('Store paketinde "Windows açılınca başlat" yok', (tester) async {
    await open(tester, capabilities: PlatformCapabilities.windows.packaged());
    expect(find.text('Kısayolla doldurma'), findsOneWidget);
    expect(find.text('Windows açılınca başlat'), findsNothing);
  });

  testWidgets('anahtarlar ayarı değiştirir', (tester) async {
    final container = await open(tester);
    await tester.tap(find.text('Kapatınca bildirim alanında çalış'));
    await tester.pumpAndSettle();
    expect(settingsOf(container).closeToTray, isFalse);
    await tester.tap(find.text('Windows açılınca başlat'));
    await tester.pumpAndSettle();
    expect(settingsOf(container).runAtStartup, isTrue);
    await tester.tap(find.text('Yavaş yaz'));
    await tester.pumpAndSettle();
    expect(settingsOf(container).typingSpeed, TypingSpeed.slow);
  });

  testWidgets('Ctrl+Alt+K kaydedilemez', (tester) async {
    final container = await open(tester);
    await tester.tap(find.text('Ctrl+Shift+L'));
    await tester.pumpAndSettle();
    await press(tester, [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.keyK,
    ]);
    expect(find.text('Ctrl+Alt+K'), findsOneWidget);
    expect(find.textContaining('AltGr'), findsOneWidget);
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Kaydet'),
    );
    expect(save.onPressed, isNull);
    expect(settingsOf(container).hotkey, Hotkey.defaults);
  });

  testWidgets('yeni kısayol kaydedilir', (tester) async {
    final container = await open(tester);
    await tester.tap(find.text('Ctrl+Shift+L'));
    await tester.pumpAndSettle();
    await press(tester, [
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.keyK,
    ]);
    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();
    expect(
      settingsOf(container).hotkey,
      const Hotkey(modifiers: Hotkey.win | Hotkey.shift, virtualKey: 0x4B),
    );
    expect(find.text('Win+Shift+K'), findsOneWidget);
  });

  testWidgets('Windows kaydedemezse hata gösterilir, eski kısayol kalır', (
    tester,
  ) async {
    final container = await open(tester);
    await tester.tap(find.text('Ctrl+Shift+L'));
    await tester.pumpAndSettle();
    await press(tester, [
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.keyK,
    ]);
    api
      ..registerResult = false
      ..calls.clear();
    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('kaydedemedi'), findsOneWidget);
    expect(settingsOf(container).hotkey, Hotkey.defaults);
    expect(api.calls, ['registerHotkey(12,75)', 'registerHotkey(6,76)']);
  });

  testWidgets('Zen eklentisi: köprü yoksa satır yok', (tester) async {
    await open(tester);
    expect(find.text('Zen eklentisi'), findsNothing);
  });

  testWidgets('Zen eklentisi: bağlı değil, bağlanınca sürüm', (tester) async {
    final browser = FakeBrowserApi();
    final link = BrowserLink(browser, listen: false);
    await open(tester, browser: link);
    await tester.pumpAndSettle();
    expect(find.text('Zen eklentisi'), findsOneWidget);
    expect(find.text('Bağlı değil · kurmak için dokun'), findsOneWidget);
    link
      ..onConnection(1, true)
      ..onMessage(1, '{"v":1,"type":"hello","version":"1.20.0"}');
    await tester.pumpAndSettle();
    expect(find.text('Bağlı · sürüm 1.20.0'), findsOneWidget);
  });

  testWidgets('Zen eklentisi: başlatılamazsa (Store sürümü) satır yok', (
    tester,
  ) async {
    final browser = FakeBrowserApi()..startResult = false;
    await open(tester, browser: BrowserLink(browser, listen: false));
    await tester.pumpAndSettle();
    expect(find.text('Zen eklentisi'), findsNothing);
  });
}
