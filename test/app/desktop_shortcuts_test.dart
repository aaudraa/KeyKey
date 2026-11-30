import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/lock/presentation/lock_screen.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:keykey/features/vault/presentation/login_edit_screen.dart';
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

  testWidgets('Esc ayrıntıyı kapatıyor', (tester) async {
    await pump(tester);
    await openPosta(tester);
    await press(tester, LogicalKeyboardKey.escape, control: false);
    expect(find.byType(LoginDetailScreen), findsNothing);
    expect(find.byKey(KkSplitView.emptyDetailKey), findsOneWidget);
  });

  testWidgets('Android kısayolları yok', (tester) async {
    await pump(tester, capabilities: PlatformCapabilities.android);
    await press(tester, LogicalKeyboardKey.keyL);
    expect(find.byType(LockScreen), findsNothing);
  });
}
