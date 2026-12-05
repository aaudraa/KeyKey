import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/ui/add_panel.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/qr_image_reader.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Windows'ta 2FA hesabı panodaki görselden eklenebilir: Win+Shift+S ile
/// ekrandaki QR kesilir, KeyKey'de yapıştırılır. Tasarım:
/// `resources/docs/windows.md`, "QR ile 2FA ekleme".
void main() {
  const link =
      'otpauth://totp/GitHub:ali@example.com?secret=JBSWY3DPEHPK3PXP'
      '&issuer=GitHub';
  const row = 'Panodaki görseli kullan';
  const hint =
      'Win+Shift+S ile ekrandaki QR kodunu seç, sonra buraya yapıştır. '
      'Okununca KeyKey panoyu temizler; pano geçmişin (Win+V) açıksa görsel '
      'orada kalır.';

  late SodiumSumo sodium;
  late FakeVaultService service;
  late FakeOtpRepository otps;
  late FakeQrImageReader images;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    service = FakeVaultService(sodium);
    otps = FakeOtpRepository();
    images = FakeQrImageReader();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(
    WidgetTester tester,
    PlatformCapabilities capabilities,
  ) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      otps: otps,
      qrImages: images,
      clock: () => DateTime.fromMillisecondsSinceEpoch(30000, isUtc: true),
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(capabilities),
      ],
    );
    await tester.tap(find.byIcon(Icons.shield_outlined));
    await settle(tester);
  }

  Future<void> openOtpPage(WidgetTester tester) async {
    await tester.tap(find.byKey(GlassNavBar.addKey));
    await settle(tester);
    await tester.tap(find.text('2FA kodu'));
    await settle(tester);
  }

  // Windows'ta "+" paneli yerine gezinme bölmesindeki Yeni menüsü:
  // Yeni > 2FA kodu > Panodaki görseli kullan.
  Future<void> openOtpMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(GlassNavBar.addKey));
    await settle(tester);
    await tester.tap(find.text('2FA kodu'));
    await settle(tester);
  }

  Finder inPanel(String text) =>
      find.descendant(of: find.byType(AddPanel), matching: find.text(text));

  testWidgets('panodaki QR görseli 2FA formunu dolduruyor', (tester) async {
    images.nextClipboard = const QrImageRead(link);
    await pump(tester, PlatformCapabilities.windows);
    await openOtpMenu(tester);
    expect(find.text(hint), findsOneWidget);
    await tester.tap(find.text(row));
    await settle(tester);

    expect(images.clipboardCalls, 1);
    expect(find.widgetWithText(TextField, 'GitHub'), findsOneWidget);
  });

  testWidgets('panoda görsel yoksa söyleniyor', (tester) async {
    images.nextClipboard = const QrClipboardEmpty();
    await pump(tester, PlatformCapabilities.windows);
    await openOtpMenu(tester);
    await tester.tap(find.text(row));
    await settle(tester);

    expect(find.text('Panoda görsel yok.'), findsOneWidget);
    expect(otps.items, isEmpty);
  });

  testWidgets('panodaki görselde QR yoksa görseldeki gibi söyleniyor', (
    tester,
  ) async {
    images.nextClipboard = const QrImageNotFound();
    await pump(tester, PlatformCapabilities.windows);
    await openOtpMenu(tester);
    await tester.tap(find.text(row));
    await settle(tester);

    expect(find.text('Görselde QR kodu bulunamadı.'), findsOneWidget);
  });

  testWidgets('2FA sekmesinde Ctrl+V panodaki görseli okuyor', (tester) async {
    images.nextClipboard = const QrImageRead(link);
    await pump(tester, PlatformCapabilities.windows);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);

    expect(images.clipboardCalls, 1);
    expect(find.widgetWithText(TextField, 'GitHub'), findsOneWidget);
  });

  testWidgets('Android menüsünde pano satırı yok, Ctrl+V bir şey yapmıyor', (
    tester,
  ) async {
    await pump(tester, PlatformCapabilities.android);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(images.clipboardCalls, 0);

    await openOtpPage(tester);
    expect(inPanel(row), findsNothing);
  });
}
