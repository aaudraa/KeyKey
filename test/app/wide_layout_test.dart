import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/app_shell.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/fluent_nav_pane.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';

/// Windows'ta geniş pencerede: solda gezinme rayı, liste ve ayrıntı yan
/// yana. Tasarım: resources/docs/windows.md, "Geniş pencere".
void main() {
  late SodiumSumo sodium;

  final posta = FakeLoginRepository.item(
    const LoginContent(
      name: 'Posta',
      username: 'ali@example.com',
      password: 'Ortak-Uzun-Parola-8xQ!',
    ),
    id: 1,
  );
  final banka = FakeLoginRepository.item(
    const LoginContent(name: 'Banka', username: 'ali', password: 'B-parola-9'),
    id: 2,
  );

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  Future<void> pump(
    WidgetTester tester, {
    required Size size,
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
      logins: FakeLoginRepository(items: [posta, banka]),
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(capabilities),
      ],
    );
  }

  Future<void> resize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await tester.pumpAndSettle();
  }

  testWidgets('geniş Windows penceresinde gezinme bölmesi var, alt çubuk yok', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 800));
    expect(find.byType(FluentNavPane), findsOneWidget);
    expect(find.byType(GlassNavBar), findsNothing);
    // Ayrıntı seçilmedi: sağda boş bölme.
    expect(find.byKey(KkSplitView.emptyDetailKey), findsOneWidget);
  });

  testWidgets('rayın zemini boyalı, pencerenin rengi görünmüyor', (
    tester,
  ) async {
    // Kabuk saydam; ray boyanmazsa arkasında Windows'un temizleme rengi
    // (siyah) görünür ve açık temada yazılar okunmaz.
    await pump(tester, size: const Size(1200, 800));
    final box = find.byKey(AppShell.wideGroundKey);
    final ground = KkGlass.of(tester.element(box)).ground;
    expect(tester.widget<ColoredBox>(box).color, ground);
    expect(ground.a, 1);
    // Bölme ve liste ile ayrıntı arasındaki ayırıcı zeminin içinde.
    expect(
      find.descendant(of: box, matching: find.byType(FluentNavPane)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: box, matching: find.byType(VerticalDivider)),
      findsOneWidget,
    );
  });

  testWidgets('kayda dokununca ayrıntı sağda, liste görünür kalıyor', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 800));
    await tester.tap(find.text('Posta'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginDetailScreen), findsOneWidget);
    expect(find.byType(VaultScreen), findsOneWidget);
    expect(find.text('Banka'), findsOneWidget);
    final listRight = tester.getTopRight(find.byType(VaultScreen)).dx;
    final detailLeft = tester.getTopLeft(find.byType(LoginDetailScreen)).dx;
    expect(detailLeft, greaterThanOrEqualTo(listRight));

    // Başka kayda geçmek ayrıntıyı değiştirir, yığın büyümez.
    await tester.tap(find.text('Banka'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginDetailScreen), findsOneWidget);
    final router = GoRouter.of(tester.element(find.byType(VaultScreen)));
    expect(
      router.state.uri.path,
      AppRoutes.vaultItem('00000000000000000000000000000002'),
    );
    expect(router.canPop(), isTrue);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(KkSplitView.emptyDetailKey), findsOneWidget);
  });

  // Windows görünümü: dar pencerede de 48 piksellik bölme; liste ve
  // ayrıntı Android'deki gibi üst üste.
  testWidgets('dar Windows penceresinde dar bölme, ayrıntı listenin yerine', (
    tester,
  ) async {
    await pump(tester, size: const Size(800, 800));
    expect(find.byType(FluentNavPane), findsOneWidget);
    expect(find.byType(GlassNavBar), findsNothing);
    await tester.tap(find.text('Posta'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginDetailScreen), findsOneWidget);
    expect(find.byType(VaultScreen), findsNothing);
  });

  testWidgets('Android tablette düzen değişmiyor', (tester) async {
    await pump(
      tester,
      size: const Size(1200, 800),
      capabilities: PlatformCapabilities.android,
    );
    expect(find.byType(FluentNavPane), findsNothing);
    expect(find.byType(GlassNavBar), findsOneWidget);
    expect(find.byKey(KkSplitView.emptyDetailKey), findsNothing);
  });

  testWidgets('pencere daralıp genişleyince düzenleme formu korunuyor', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 800));
    await tester.tap(find.text('Posta'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Düzenle'));
    await tester.pumpAndSettle();
    final name = find.widgetWithText(TextField, 'Posta');
    await tester.enterText(name, 'Posta kutusu');

    await resize(tester, const Size(800, 800));
    expect(find.widgetWithText(TextField, 'Posta kutusu'), findsOneWidget);
    await resize(tester, const Size(1200, 800));
    expect(find.widgetWithText(TextField, 'Posta kutusu'), findsOneWidget);
  });

  testWidgets('Tab sırası ray, liste, sonra ayrıntı', (tester) async {
    await pump(tester, size: const Size(1200, 800));
    await tester.tap(find.text('Posta'));
    await tester.pumpAndSettle();

    String? region() {
      final context = FocusManager.instance.primaryFocus?.context;
      if (context == null) return null;
      if (context.findAncestorWidgetOfExactType<FluentNavPane>() != null) {
        return 'ray';
      }
      if (context.findAncestorWidgetOfExactType<VaultScreen>() != null) {
        return 'liste';
      }
      if (context.findAncestorWidgetOfExactType<LoginDetailScreen>() != null) {
        return 'ayrıntı';
      }
      return null;
    }

    // Odak baştan başlar; bir tur boyunca bölgelerin sırası yazılır.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    final order = <String>[];
    for (var i = 0; i < 80; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final r = region();
      if (r == null) continue;
      if (order.isNotEmpty && order.last == r) continue;
      if (order.contains(r)) break; // Tur tamamlandı.
      order.add(r);
    }
    // Başlangıç noktası odak kapsamına bağlı; döngü sırası önemli.
    expect(order, hasLength(3));
    final start = order.indexOf('ray');
    expect(
      [...order.skip(start), ...order.take(start)],
      ['ray', 'liste', 'ayrıntı'],
    );
  });

  testWidgets('daralınca seçili kayıt tam ekran ayrıntı oluyor', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 800));
    await tester.tap(find.text('Posta'));
    await tester.pumpAndSettle();
    await resize(tester, const Size(800, 800));
    expect(find.byType(LoginDetailScreen), findsOneWidget);
    expect(find.byType(VaultScreen), findsNothing);
    await resize(tester, const Size(1200, 800));
    expect(find.byType(LoginDetailScreen), findsOneWidget);
    expect(find.byType(VaultScreen), findsOneWidget);
  });
}
