
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/autofill/presentation/quick_fill_overlay.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../../support/fake_desktop_api.dart';
import '../../../support/fake_vault_service.dart';

LoginItem item(int id, String name, {String username = 'furkan'}) => LoginItem(
  id: Uint8List.fromList([id]),
  content: LoginContent(
    name: name,
    username: username,
    password: 'parola-$name',
  ),
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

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

  Future<void> open(WidgetTester tester, {required VaultStatus status}) async {
    await pumpKeyKey(
      tester,
      status: status,
      service: service,
      logins: FakeLoginRepository(
        items: [
          item(1, 'Discord'),
          item(2, 'Steam', username: 'steamci'),
        ],
      ),
      extraOverrides: [desktopBridgeProvider.overrideWithValue(bridge)],
    );
    bridge.onHotkey(QuickFillTargetInfo(exeName: 'steam.exe', title: 'Steam'));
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

  testWidgets('yazılamazsa neden gösterilir', (tester) async {
    api.typeResult = TypeResult.elevated;
    await open(tester, status: VaultOpen(service.newSession()));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.textContaining('yönetici olarak'), findsOneWidget);
  });
}
