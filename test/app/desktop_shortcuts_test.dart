import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/lock/presentation/lock_screen.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:keykey/features/vault/presentation/login_edit_screen.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';

/// Windows klavye kısayolları. Tasarım: resources/docs/windows.md, "Geniş
/// pencere".
void main() {
  late SodiumSumo sodium;
  late RecordingClipboard clipboard;

  final posta = FakeLoginRepository.item(
    const LoginContent(
      name: 'Posta',
      username: 'ali@example.com',
      password: 'Ortak-Uzun-Parola-8xQ!',
    ),
    id: 1,
  );

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() => clipboard = RecordingClipboard());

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
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool control = true,
  }) async {
    if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> openPosta(WidgetTester tester) async {
    await tester.tap(find.text('Posta'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginDetailScreen), findsOneWidget);
  }

  testWidgets('Ctrl+L kasayı kilitliyor', (tester) async {
    await pump(tester);
    await press(tester, LogicalKeyboardKey.keyL);
    expect(find.byType(LockScreen), findsOneWidget);
  });

  testWidgets('seçili kayıtta Ctrl+C parolayı, Ctrl+B kullanıcı adını '
      'korunan panoya kopyalıyor', (tester) async {
    await pump(tester);
    await openPosta(tester);
    await press(tester, LogicalKeyboardKey.keyC);
    await press(tester, LogicalKeyboardKey.keyB);
    expect(clipboard.copied, ['Ortak-Uzun-Parola-8xQ!', 'ali@example.com']);
  });

  testWidgets('Ctrl+F arama kutusuna odaklanıyor; kutudayken Ctrl+C '
      'parolayı kopyalamıyor', (tester) async {
    await pump(tester);
    await openPosta(tester);
    await press(tester, LogicalKeyboardKey.keyF);
    final focused = FocusManager.instance.primaryFocus?.context;
    expect(
      focused?.findAncestorStateOfType<EditableTextState>(),
      isNotNull,
      reason: 'arama kutusu odakta',
    );
    await press(tester, LogicalKeyboardKey.keyC);
    expect(clipboard.copied, isEmpty);
  });

  testWidgets('Ctrl+N parola sekmesinde yeni parola açıyor', (tester) async {
    await pump(tester);
    await press(tester, LogicalKeyboardKey.keyN);
    expect(find.byType(LoginEditScreen), findsOneWidget);
  });

  testWidgets('düzenleme formunda Ctrl+N yazılanları atmıyor', (tester) async {
    await pump(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(AppRoutes.vaultItemEdit(loginIdHex(posta.id)));
    await tester.pumpAndSettle();
    expect(find.byType(LoginEditScreen), findsOneWidget);
    final name = find.widgetWithText(TextField, 'Posta');
    await tester.enterText(name, 'Posta (iş)');
    await tester.pump();

    await press(tester, LogicalKeyboardKey.keyN);

    expect(find.byType(LoginEditScreen), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Posta (iş)'), findsOneWidget);
  });

  // Gerçek yol: ayrıntıdaki Düzenle formu push ile açar; gezginin adresi
  // ayrıntıda kalır, koruma en üstteki eşleşmeye bakmalı.
  testWidgets('Düzenle ile açılan formda Ctrl+N yazılanları atmıyor', (
    tester,
  ) async {
    await pump(tester);
    await openPosta(tester);
    await tester.tap(find.byIcon(Icons.edit_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(LoginEditScreen), findsOneWidget);
    final name = find.widgetWithText(TextField, 'Posta');
    await tester.enterText(name, 'Posta (iş)');
    await tester.pump();

    await press(tester, LogicalKeyboardKey.keyN);

    expect(find.byType(LoginEditScreen), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Posta (iş)'), findsOneWidget);
  });

  // Geniş ve dar düzende liste ayrı yerlerde kurulur; pencere eşiği
  // geçince arama ve süzgeç kaybolmamalı.
  testWidgets('pencere daralınca arama kalıyor', (tester) async {
    await pump(tester);
    await press(tester, LogicalKeyboardKey.keyF);
    tester.testTextInput.enterText('pos');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'pos'), findsOneWidget);

    tester.view.physicalSize = const Size(600, 900);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'pos'), findsOneWidget);
  });

  testWidgets('Esc ayrıntıyı kapatıyor', (tester) async {
    await pump(tester);
    await openPosta(tester);
    await press(tester, LogicalKeyboardKey.escape, control: false);
    expect(find.byType(LoginDetailScreen), findsNothing);
    expect(find.byKey(KkSplitView.emptyDetailKey), findsOneWidget);
  });

  /// Tab'a [limit] kez basar; odak "Posta" satırına gelirse true.
  Future<bool> tabToPosta(WidgetTester tester, {int limit = 12}) async {
    for (var i = 0; i < limit; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus;
      final context = focused?.context;
      if (focused is FocusScopeNode || context == null) continue;
      final row = find.descendant(
        of: find.byElementPredicate((element) => element == context),
        matching: find.text('Posta'),
      );
      if (row.evaluate().isNotEmpty) return true;
    }
    return false;
  }

  testWidgets('kayıt seçili değilken Tab listede geziyor', (tester) async {
    // Ekran Okuyucusu kullanan biri kasayı fareyle değil Tab'la gezer.
    await pump(tester);
    expect(await tabToPosta(tester), isTrue);
  });

  testWidgets('kayıt kapatılınca Tab yine listede geziyor', (tester) async {
    await pump(tester);
    await openPosta(tester);
    await press(tester, LogicalKeyboardKey.escape, control: false);
    expect(find.byKey(KkSplitView.emptyDetailKey), findsOneWidget);
    expect(await tabToPosta(tester), isTrue);
  });

  testWidgets('Android kısayolları yok', (tester) async {
    await pump(tester, capabilities: PlatformCapabilities.android);
    await press(tester, LogicalKeyboardKey.keyL);
    expect(find.byType(LockScreen), findsNothing);
  });
}
