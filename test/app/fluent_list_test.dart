import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_card.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';

/// Windows görünümü: listelerde 48 piksellik satırlar ve sağ tık menüsü.
/// Tasarım: resources/docs/windows-gorunumu.md, "Sayfalar".
void main() {
  late SodiumSumo sodium;
  late RecordingClipboard clipboard;
  late FakeLoginRepository logins;

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() {
    clipboard = RecordingClipboard();
    logins = FakeLoginRepository(
      items: [
        FakeLoginRepository.item(
          const LoginContent(
            name: 'Posta',
            username: 'ali@example.com',
            password: 'Ortak-Uzun-Parola-8xQ!',
          ),
          id: 1,
        ),
      ],
    );
  });

  Future<void> pump(
    WidgetTester tester, {
    PlatformCapabilities capabilities = PlatformCapabilities.windows,
  }) async {
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = FakeVaultService(sodium);
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      logins: logins,
      clipboard: clipboard,
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(capabilities),
      ],
    );
    GoRouter.of(tester.element(find.byType(Navigator).first))
        .go(AppRoutes.logins);
    await tester.pumpAndSettle();
  }

  Finder row() => find.descendant(
    of: find.byType(VaultScreen),
    matching: find.widgetWithText(KkCard, 'Posta'),
  );

  Future<void> rightClick(WidgetTester tester) async {
    await tester.tap(row(), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
  }

  testWidgets('satır 48 piksel', (tester) async {
    await pump(tester);
    expect(tester.getSize(row()).height, 48);
  });

  testWidgets('sağ tık: kopyalama, düzenleme, favori ve çöp', (tester) async {
    await pump(tester);
    await rightClick(tester);
    for (final label in [
      'Kullanıcı adını kopyala',
      'Parolayı kopyala',
      'Düzenle',
      'Favorilere ekle',
      'Çöp kutusuna taşı',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(find.text('Parolayı kopyala'));
    await tester.pumpAndSettle();
    await rightClick(tester);
    await tester.tap(find.text('Kullanıcı adını kopyala'));
    await tester.pumpAndSettle();
    expect(clipboard.copied, ['Ortak-Uzun-Parola-8xQ!', 'ali@example.com']);

    await rightClick(tester);
    await tester.tap(find.text('Favorilere ekle'));
    await tester.pumpAndSettle();
    expect(logins.items.single.content.favorite, isTrue);
    await rightClick(tester);
    expect(find.text('Favorilerden çıkar'), findsOneWidget);
    await tester.tap(find.text('Düzenle'));
    await tester.pumpAndSettle();
    expect(
      GoRouter.of(tester.element(find.byType(Navigator).first)).state.uri.path,
      AppRoutes.vaultItemEdit('00000000000000000000000000000001'),
    );
  });

  testWidgets('sağ tık: çöp kutusuna taşı', (tester) async {
    await pump(tester);
    await rightClick(tester);
    await tester.tap(find.text('Çöp kutusuna taşı'));
    await tester.pumpAndSettle();
    expect(logins.items.single.content.trashedAt, isNotNull);
    expect(row(), findsNothing);
    expect(find.text('Çöp kutusuna taşındı.'), findsOneWidget);
  });

  testWidgets('Android tablette sağ tık menüsü yok', (tester) async {
    await pump(tester, capabilities: PlatformCapabilities.android);
    await rightClick(tester);
    expect(find.text('Çöp kutusuna taşı'), findsNothing);
  });
}
