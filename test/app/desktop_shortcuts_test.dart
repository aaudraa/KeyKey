import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/fluent_nav_pane.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/lock/presentation/lock_screen.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:keykey/features/vault/presentation/card_edit_screen.dart';
import 'package:keykey/features/vault/presentation/kasa_screen.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:keykey/features/vault/presentation/login_edit_screen.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';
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
      cards: FakeRecordRepository<CardContent>(
        items: [
          FakeRecordRepository.item(
            CardContent(name: 'Maaş kartı', number: '4111111111111111'),
            id: 2,
          ),
        ],
      ),
      notes: FakeRecordRepository<NoteContent>(
        items: [
          FakeRecordRepository.item(
            NoteContent(name: 'Wi-Fi', text: 'ev ağı'),
            id: 3,
          ),
        ],
      ),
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

  testWidgets('Ctrl+N Kasa özetinde ve Ana sayfada Yeni menüsünü açıyor', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(_railLabel('Kasa'));
    await tester.pumpAndSettle();
    expect(find.byType(KasaScreen), findsOneWidget);
    // Windows'ta "+" paneli yerine bölmedeki **+ Yeni** menüsü.
    await press(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Güçlü parola üret'), findsOneWidget);
    expect(find.byType(LoginEditScreen), findsNothing);
    await press(tester, LogicalKeyboardKey.escape, control: false);
    expect(find.text('Güçlü parola üret'), findsNothing);

    await tester.tap(_railLabel('Ana sayfa'));
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Güçlü parola üret'), findsOneWidget);
  });

  testWidgets('Kartlar listesinde Ctrl+N yeni kart; solda kartlar', (
    tester,
  ) async {
    await pump(tester);
    await openList(tester, 'Kartlar');
    expect(find.text('Maaş kartı'), findsOneWidget);
    expect(find.byKey(KkSplitView.emptyDetailKey), findsOneWidget);
    await press(tester, LogicalKeyboardKey.keyN);
    expect(find.byType(CardEditScreen), findsOneWidget);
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

  // Fareyle başka sekmeye geçince odak gizlenen sekmede kalıyordu: Tab
  // görünmeyen satırlarda dolaşıyor, Esc yanlış gezgine gidiyordu.
  testWidgets('sekme değişince odak gizlenen sekmede kalmıyor', (tester) async {
    await pump(tester);
    expect(await tabToPosta(tester), isTrue);

    await tester.tap(_railLabel('2FA'));
    await tester.pumpAndSettle();

    final context = FocusManager.instance.primaryFocus?.context;
    final inPasswords =
        context != null &&
        find
            .ancestor(
              of: find.byElementPredicate((element) => element == context),
              matching: find.byType(VaultScreen),
            )
            .evaluate()
            .isNotEmpty;
    expect(inPasswords, isFalse);
  });

  // Masaüstünde fareyle bir bölmeye tıklayınca klavye odağı da oraya
  // geçmeli; yoksa Tab eski yerden devam ediyordu.
  testWidgets('ayrıntıya tıklayınca Tab ayrıntıda ilerliyor', (tester) async {
    await pump(tester);
    await openPosta(tester);
    // Listeye tıklanınca odak listeye geçer (ayrıntı açılınca oradaydı).
    await tester.tap(find.text('Posta').first);
    await tester.pumpAndSettle();
    expect(await tabToPosta(tester), isTrue);

    await tester.tap(find.text('ali@example.com').last);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    final context = FocusManager.instance.primaryFocus?.context;
    final inDetail =
        context != null &&
        find
            .ancestor(
              of: find.byElementPredicate((element) => element == context),
              matching: find.byType(LoginDetailScreen),
            )
            .evaluate()
            .isNotEmpty;
    expect(inDetail, isTrue);
  });

  testWidgets(
    'yan menüye fareyle basınca odak eski sekme düğmesinde kalmıyor',
    (tester) async {
      await pump(tester);
      // Klavyeyle 2FA düğmesine gelinmiş gibi.
      final otpTab = Focus.of(tester.element(find.text('2FA')))..requestFocus();
      await tester.pumpAndSettle();
      expect(otpTab.hasPrimaryFocus, isTrue);

      await tester.tap(_railLabel('Ana sayfa'));
      await tester.pumpAndSettle();
      expect(otpTab.hasPrimaryFocus, isFalse);
    },
  );

  // Fareyle sekme değiştirip dönünce Tab listede kalınan yerden devam
  // ediyordu; yan menüye basmak odağı en başa almalı.
  testWidgets('fareyle sekme değişince Tab baştan başlıyor', (tester) async {
    await pump(tester);
    expect(await tabToPosta(tester), isTrue);

    await tester.tap(_railLabel('2FA'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.tap(_railLabel('Kasa'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    // Odak yan menüden başlar (basılan sekme), listedeki eski yerden değil.
    final context = FocusManager.instance.primaryFocus?.context;
    final inList =
        context != null &&
        find
            .ancestor(
              of: find.byElementPredicate((element) => element == context),
              matching: find.byType(VaultScreen),
            )
            .evaluate()
            .isNotEmpty;
    expect(context, isNotNull);
    expect(inList, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  /// Tab'a basarak "Diğer işlemler" düğmesine gelinebiliyor mu.
  Future<bool> tabReachesMenu(WidgetTester tester) async {
    final menus = find.byTooltip('Diğer işlemler').evaluate().toSet();
    for (var i = 0; i < 30; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final context = FocusManager.instance.primaryFocus?.context;
      if (context == null) continue;
      final hit = menus.any((menu) {
        var found = false;
        (context as Element).visitAncestorElements((element) {
          if (element == menu) found = true;
          return !found;
        });
        return found ||
            find
                .descendant(
                  of: find.byElementPredicate((e) => e == context),
                  matching: find.byElementPredicate((e) => e == menu),
                )
                .evaluate()
                .isNotEmpty;
      });
      if (hit) return true;
    }
    return false;
  }

  for (final (tab, item) in const [
    ('Parolalar', 'Posta'),
    ('Kartlar', 'Maaş kartı'),
    ('Notlar', 'Wi-Fi'),
  ]) {
    testWidgets('$tab: Tab ile Diğer işlemler düğmesine geliniyor', (
      tester,
    ) async {
      await pump(tester);
      await openList(tester, tab);
      expect(await tabReachesMenu(tester), isTrue, reason: 'liste');

      await tester.tap(find.text(item).first);
      await tester.pumpAndSettle();
      expect(await tabReachesMenu(tester), isTrue, reason: 'ayrıntı');
    });
  }

  testWidgets('odak listedeyken de Esc ayrıntıyı kapatıyor', (tester) async {
    await pump(tester);
    await openPosta(tester);
    await tester.tap(_railLabel('2FA'));
    await tester.pumpAndSettle();
    await tester.tap(_railLabel('Kasa'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginDetailScreen), findsOneWidget);

    await press(tester, LogicalKeyboardKey.escape, control: false);
    expect(find.byType(LoginDetailScreen), findsNothing);
    expect(find.byKey(KkSplitView.emptyDetailKey), findsOneWidget);
  });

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

  // Liste bitince Tab başa, soldaki menüye dönmeli; arama ile Diğer
  // işlemler arasında dönüp durmamalı.
  for (final tab in const ['Parolalar', 'Kartlar']) {
    testWidgets('$tab: liste bitince Tab yan menüye dönüyor', (tester) async {
      await pump(tester);
      await openList(tester, tab);
      final rail = find.byType(FluentNavPane);
      var reachedRail = false;
      var leftRail = false;
      for (var i = 0; i < 30 && !reachedRail; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final context = FocusManager.instance.primaryFocus?.context;
        final inRail =
            context != null &&
            find
                .ancestor(
                  of: find.byElementPredicate((element) => element == context),
                  matching: rail,
                )
                .evaluate()
                .isNotEmpty;
        if (!inRail) leftRail = true;
        if (inRail && leftRail) reachedRail = true;
      }
      expect(reachedRail, isTrue);
    });
  }

  testWidgets('Android kısayolları yok', (tester) async {
    await pump(tester, capabilities: PlatformCapabilities.android);
    await press(tester, LogicalKeyboardKey.keyL);
    expect(find.byType(LockScreen), findsNothing);
  });
}

/// Yan menüdeki sekme adı; ekranın başlığı da aynı adı taşıyor.
Finder _railLabel(String label) =>
    find.descendant(of: find.byType(FluentNavPane), matching: find.text(label));

/// Yan menüden Kasa'ya (etkin sekmede bir üst ekrana döner), oradan soldaki
/// Kasa özetinde [label] listesine.
Future<void> openList(WidgetTester tester, String label) async {
  for (var i = 0; i < 4; i++) {
    if (find.byType(KasaScreen).evaluate().isNotEmpty) break;
    await tester.tap(_railLabel('Kasa'));
    await tester.pumpAndSettle();
  }
  await tester.tap(
    find.descendant(of: find.byType(KasaScreen), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}
