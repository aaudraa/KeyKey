import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/fluent_nav_pane.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/lock/presentation/lock_screen.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';

/// Windows görünümü: soldaki gezinme bölmesi (NavigationView). Tasarım:
/// resources/docs/windows-gorunumu.md, "Gezinme bölmesi". Proje sahibi
/// (2026-12-04): bilgisayar sürümü bir Windows programı gibi hissettirmiyor.
void main() {
  late SodiumSumo sodium;

  setUpAll(() async => sodium = await SodiumSumoInit.init());

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1200, 800),
    PlatformCapabilities capabilities = PlatformCapabilities.windows,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = FakeVaultService(sodium);
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      location: AppRoutes.home,
      logins: FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(name: 'Posta', password: 'p'),
            id: 1,
          ),
        ],
      ),
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(capabilities),
      ],
    );
  }

  Finder pane() => find.byType(FluentNavPane);
  Finder inPane(Finder finder) => find.descendant(of: pane(), matching: finder);
  String path(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Navigator).first)).state.uri.path;

  testWidgets('geniş pencerede adlı bölme; alt menü yok', (tester) async {
    await pump(tester);
    expect(pane(), findsOneWidget);
    expect(find.byType(GlassNavBar), findsNothing);
    expect(tester.getSize(pane()).width, FluentNavPane.expandedWidth);
    for (final label in ['Yeni', 'Ana sayfa', 'Kasa', '2FA', 'Kilitle']) {
      expect(inPane(find.text(label)), findsOneWidget, reason: label);
    }
    expect(inPane(find.text('Ayarlar')), findsOneWidget);
    // Ayarlar ve Kilitle en altta.
    expect(
      tester.getTopLeft(inPane(find.text('Ayarlar'))).dy,
      greaterThan(tester.getTopLeft(inPane(find.text('2FA'))).dy + 200),
    );
  });

  for (final width in [900.0, 700.0]) {
    testWidgets('${width.toInt()} genişlikte 48 piksel, adlar ipucunda', (
      tester,
    ) async {
      await pump(tester, size: Size(width, 800));
      expect(tester.getSize(pane()).width, FluentNavPane.compactWidth);
      expect(find.byType(GlassNavBar), findsNothing);
      expect(inPane(find.text('Kasa')), findsNothing);
      expect(inPane(find.byTooltip('Kasa')), findsOneWidget);
    });
  }

  testWidgets('☰ bölmeyi açıp kapatır', (tester) async {
    await pump(tester, size: const Size(900, 800));
    final toggle = inPane(find.byTooltip('Gezinmeyi aç ya da kapat'));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getSize(pane()).width, FluentNavPane.expandedWidth);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getSize(pane()).width, FluentNavPane.compactWidth);
  });

  testWidgets('sekmeye tıklayınca gider, seçili satır bildirilir', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(inPane(find.text('Kasa')));
    await tester.pumpAndSettle();
    expect(path(tester), AppRoutes.vault);
    expect(
      tester.getSemantics(inPane(find.text('Kasa'))),
      isSemantics(
        label: 'Kasa',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(inPane(find.text('Ayarlar')));
    await tester.pumpAndSettle();
    expect(path(tester), AppRoutes.settings);
  });

  testWidgets('Yeni menüsü: Parola yeni parola formunu açar', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(GlassNavBar.addKey));
    await tester.pumpAndSettle();
    for (final label in ['Parola', '2FA kodu', 'Kart', 'Not']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Güçlü parola üret'), findsOneWidget);
    await tester.tap(find.text('Parola').last);
    await tester.pumpAndSettle();
    expect(path(tester), AppRoutes.vaultNew);
  });

  testWidgets('Kilitle kasayı kilitler', (tester) async {
    await pump(tester);
    await tester.tap(inPane(find.text('Kilitle')));
    await tester.pumpAndSettle();
    expect(find.byType(LockScreen), findsOneWidget);
  });

  // Fluent'in tip ölçeği: sayfa başlığı 28 yarı kalın.
  testWidgets('sayfa başlığı 28 yarı kalın', (tester) async {
    await pump(tester);
    await tester.tap(inPane(find.text('Kasa')));
    await tester.pumpAndSettle();
    final title = tester.widget<Text>(
      find.descendant(of: find.byType(AppBar), matching: find.text('Kasa')),
    );
    expect(title.style?.fontSize, 28);
    expect(title.style?.fontWeight, FontWeight.w600);
  });

  testWidgets('Android tablette bölme yok, alt menü var', (tester) async {
    await pump(tester, capabilities: PlatformCapabilities.android);
    expect(pane(), findsNothing);
    expect(find.byType(GlassNavBar), findsOneWidget);
  });
}
