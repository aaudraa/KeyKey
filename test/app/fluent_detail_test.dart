import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_round_action.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/presentation/detail_action_bar.dart';
import 'package:keykey/features/vault/presentation/detail_fields.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';

/// Windows görünümü: kayıt ayrıntısında başlığın altında komut çubuğu;
/// telefondaki yuvarlak düğmeler ve alttaki eylem çubuğu yok. Tasarım:
/// resources/docs/windows-gorunumu.md, "Sayfalar".
void main() {
  late SodiumSumo sodium;
  late RecordingClipboard clipboard;

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() => clipboard = RecordingClipboard());

  final posta = FakeLoginRepository.item(
    const LoginContent(
      name: 'Posta',
      username: 'ali@example.com',
      password: 'Ortak-Uzun-Parola-8xQ!',
      urls: ['https://posta.example.com'],
    ),
    id: 1,
  );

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
      logins: FakeLoginRepository(items: [posta]),
      clipboard: clipboard,
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(capabilities),
      ],
    );
    GoRouter.of(tester.element(find.byType(Navigator).first))
        .go(AppRoutes.vaultItem('00000000000000000000000000000001'));
    await tester.pumpAndSettle();
  }

  Finder inDetail(Finder finder) =>
      find.descendant(of: find.byType(LoginDetailScreen), matching: finder);

  testWidgets('komutlar başlığın altında, yuvarlak düğme ve alt çubuk yok', (
    tester,
  ) async {
    await pump(tester);
    final copy = inDetail(
      find.widgetWithText(FilledButton, 'Parolayı kopyala'),
    );
    expect(copy, findsOneWidget);
    expect(
      inDetail(find.widgetWithText(OutlinedButton, 'Kullanıcı adı')),
      findsOneWidget,
    );
    expect(find.byKey(KkRoundAction.circleKey), findsNothing);
    expect(
      find.descendant(
        of: find.byType(DetailActionBar),
        matching: find.byType(FilledButton),
      ),
      findsNothing,
    );
    // Komutlar alanlardan önce, 32 piksel.
    expect(
      tester.getTopLeft(copy).dy,
      lessThan(tester.getTopLeft(find.byType(DetailFieldGroup).first).dy),
    );
    expect(tester.getSize(copy).height, 32);
    // Düzenle, Favori ve Siteyi aç da komut satırında, yalnızca simgeli
    // (32 × 32). Satır dar bölmede alta kayabilir (Wrap); alanlardan önce.
    for (final label in ['Düzenle', 'Favori', 'Siteyi aç']) {
      final command = find.descendant(
        of: find.byType(DetailRoundActions),
        matching: find.byTooltip(label),
      );
      expect(command, findsOneWidget, reason: label);
      expect(tester.getSize(command), const Size(32, 32), reason: label);
      expect(
        tester.getBottomLeft(command).dy,
        lessThan(tester.getTopLeft(find.byType(DetailFieldGroup).first).dy),
        reason: label,
      );
    }

    await tester.tap(copy);
    await tester.pumpAndSettle();
    await tester.tap(
      inDetail(find.widgetWithText(OutlinedButton, 'Kullanıcı adı')),
    );
    await tester.pumpAndSettle();
    expect(clipboard.copied, ['Ortak-Uzun-Parola-8xQ!', 'ali@example.com']);
  });

  testWidgets('Windows görünümünde menü payı küçük', (tester) async {
    await pump(tester);
    expect(navClearance(tester.element(find.byType(LoginDetailScreen))), 24);
  });

  testWidgets('Android tablette yuvarlak düğmeler ve alt çubuk kalıyor', (
    tester,
  ) async {
    await pump(tester, capabilities: PlatformCapabilities.android);
    expect(find.byKey(KkRoundAction.circleKey), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(DetailActionBar),
        matching: find.byType(FilledButton),
      ),
      findsNWidgets(2),
    );
  });
}
