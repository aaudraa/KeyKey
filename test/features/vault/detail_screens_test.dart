import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_round_action.dart';
import 'package:keykey/app/ui/record_avatar.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/card_number.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:keykey/features/vault/presentation/card_detail_screen.dart';
import 'package:keykey/features/vault/presentation/card_face.dart';
import 'package:keykey/features/vault/presentation/detail_action_bar.dart';
import 'package:keykey/features/vault/presentation/detail_header.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/features/vault/presentation/note_detail_screen.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Kayıt ayrıntıları (tasarım belgesi, "Kayıt ayrıntısı").
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;
  late FakeLoginRepository logins;
  late FakeRecordRepository<CardContent> cards;
  late FakeRecordRepository<NoteContent> notes;
  late RecordingClipboard clipboard;
  late FakeRecentRecordsStore recents;

  setUpAll(() async => sodium = await SodiumSumoInit.init());

  setUp(() {
    service = FakeVaultService(sodium);
    clipboard = RecordingClipboard();
    recents = FakeRecentRecordsStore();
    logins = FakeLoginRepository(
      items: [
        FakeLoginRepository.item(
          const LoginContent(
            name: 'Posta',
            username: 'furkan@example.com',
            password: 'posta-parolasi',
            urls: ['https://mail.example.com/giris'],
            folder: 'Kişisel',
          ),
          id: 1,
        ),
        FakeLoginRepository.item(
          const LoginContent(name: 'Banka', password: 'banka', folder: 'Para'),
          id: 2,
        ),
      ],
    );
    cards = FakeRecordRepository<CardContent>(
      items: [
        FakeRecordRepository.item(
          CardContent(
            name: 'Maaş kartı',
            number: '4111111111111111',
            expiry: CardExpiry(month: 12, year: 2099),
          ),
          id: 60,
        ),
      ],
    );
    notes = FakeRecordRepository<NoteContent>(
      items: [
        FakeRecordRepository.item(
          NoteContent(name: 'Ev Wi-Fi', text: 'parola: kirmizi-kapi'),
          id: 80,
        ),
      ],
    );
  });

  Future<void> open(WidgetTester tester, String location) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      logins: logins,
      cards: cards,
      notes: notes,
      clipboard: clipboard,
      recents: recents,
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(VaultScreen))).push(location),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openPosta(WidgetTester tester) =>
      open(tester, AppRoutes.vaultItem(loginIdHex(logins.items.first.id)));

  List<String> roundLabels(WidgetTester tester) => [
    for (final action in tester.widgetList<KkRoundAction>(
      find.byType(KkRoundAction),
    ))
      action.label,
  ];

  group('parola', () {
    testWidgets('tepede 88lik avatar, ad ve alan adı; ışık kaydın renginde', (
      tester,
    ) async {
      await openPosta(tester);
      final header = find.byType(DetailHeader);
      expect(
        tester
            .widget<RecordAvatar>(
              find.descendant(of: header, matching: find.byType(RecordAvatar)),
            )
            .size,
        88,
      );
      expect(
        find.descendant(of: header, matching: find.text('Posta')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: header, matching: find.text('mail.example.com')),
        findsOneWidget,
      );
      final scaffold = tester.widget<KkScaffold>(
        find
            .descendant(
              of: find.byType(LoginDetailScreen),
              matching: find.byType(KkScaffold),
            )
            .first,
      );
      expect(
        scaffold.glow,
        itemToneOf(
          itemColorFor(logins.items.first.id),
          Theme.of(tester.element(header)).brightness,
        ).glow,
      );
    });

    testWidgets('yuvarlak eylemler: Düzenle, Favori, Siteyi aç', (
      tester,
    ) async {
      await openPosta(tester);
      expect(roundLabels(tester), ['Düzenle', 'Favori', 'Siteyi aç']);
    });

    testWidgets('adres yoksa üçüncü eylem yok', (tester) async {
      await open(tester, AppRoutes.vaultItem(loginIdHex(logins.items[1].id)));
      expect(roundLabels(tester), ['Düzenle', 'Favori']);
    });

    testWidgets('favori düğmesi açıp kapatır, okunuşu değişir', (tester) async {
      await openPosta(tester);
      KkRoundAction favorite() => tester.widget<KkRoundAction>(
        find.widgetWithText(KkRoundAction, 'Favori'),
      );
      expect(favorite().selected, isFalse);
      expect(favorite().icon, Icons.star_outline_rounded);

      await tester.tap(find.widgetWithText(KkRoundAction, 'Favori'));
      await tester.pumpAndSettle();
      expect(logins.items.first.content.favorite, isTrue);
      expect(favorite().selected, isTrue);
      expect(favorite().icon, Icons.star_rounded);

      await tester.tap(find.widgetWithText(KkRoundAction, 'Favori'));
      await tester.pumpAndSettle();
      expect(logins.items.first.content.favorite, isFalse);
    });

    testWidgets('eylem çubuğu: ikincil solda, ana sağda ve daha geniş', (
      tester,
    ) async {
      await openPosta(tester);
      final bar = find.byType(DetailActionBar);
      final secondary = tester.getRect(
        find.descendant(of: bar, matching: find.text('Kullanıcı adı')),
      );
      final primary = tester.getRect(
        find.descendant(of: bar, matching: find.text('Parolayı kopyala')),
      );
      expect(secondary.center.dx, lessThan(primary.center.dx));
      final buttons = tester
          .widgetList<ButtonStyleButton>(
            find.descendant(
              of: bar,
              matching: find.bySubtype<ButtonStyleButton>(),
            ),
          )
          .toList();
      expect(buttons, hasLength(2));
      final widths = [
        for (final finder in [
          find.ancestor(
            of: find.text('Kullanıcı adı'),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
          find.ancestor(
            of: find.text('Parolayı kopyala'),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        ])
          tester.getSize(finder.first).width,
      ];
      expect(widths[1], greaterThan(widths[0]));
    });

    testWidgets('Parolayı kopyala panoya ve son kullanılanlara yazar', (
      tester,
    ) async {
      await openPosta(tester);
      await tester.tap(find.text('Parolayı kopyala'));
      await tester.pump();
      expect(clipboard.copied, ['posta-parolasi']);
      await tester.tap(
        find.descendant(
          of: find.byType(DetailActionBar),
          matching: find.text('Kullanıcı adı'),
        ),
      );
      await tester.pump();
      expect(clipboard.copied.last, 'furkan@example.com');
      await tester.pumpAndSettle();
      expect([
        for (final use in recents.saved.vault) loginIdHex(use.id),
      ], contains(loginIdHex(logins.items.first.id)));
    });

    testWidgets('altta klasör ve son değişiklik', (tester) async {
      await openPosta(tester);
      expect(find.textContaining('Kişisel klasöründe · '), findsOneWidget);
      expect(find.textContaining('Son değişiklik: '), findsOneWidget);
    });

    testWidgets('⋮ menüsünde klasöre ve çöp kutusuna taşıma', (tester) async {
      await openPosta(tester);
      await tester.tap(find.byTooltip('Diğer işlemler'));
      await tester.pumpAndSettle();
      expect(find.text('Favorilere ekle'), findsNothing);
      expect(find.text('Çöp kutusuna taşı'), findsOneWidget);
      await tester.tap(find.text('Klasöre taşı'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Para'));
      await tester.pumpAndSettle();
      expect(logins.items.first.content.folder, 'Para');
      expect(find.textContaining('Para klasöründe · '), findsOneWidget);
    });

    testWidgets('uzun ad başlıkta iki satırda kesilir', (tester) async {
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            LoginContent(name: 'Çok uzun ad ' * 12, password: 'x'),
            id: 1,
          ),
        ],
      );
      await openPosta(tester);
      final title = tester.widget<Text>(
        find.descendant(
          of: find.byType(DetailHeader),
          matching: find.textContaining('Çok uzun ad'),
        ),
      );
      expect(title.maxLines, 2);
      expect(title.overflow, TextOverflow.ellipsis);
      expect(tester.takeException(), isNull);
    });

    testWidgets('kayıt başka yerden silinince "Bu kayıt artık yok"', (
      tester,
    ) async {
      await openPosta(tester);
      await ProviderScope.containerOf(
            tester.element(find.byType(LoginDetailScreen)),
          )
          .read(loginsControllerProvider.notifier)
          .deletePermanently(logins.items.first);
      await tester.pumpAndSettle();
      expect(find.text('Bu kayıt artık yok.'), findsOneWidget);
      expect(find.byType(DetailActionBar), findsNothing);
    });
  });

  group('kart', () {
    Future<void> openCard(WidgetTester tester) =>
        open(tester, AppRoutes.cardItem(loginIdHex(cards.items.first.id)));

    testWidgets('tepede kart yüzü, ad ve türü', (tester) async {
      await openCard(tester);
      final header = find.byType(DetailHeader);
      expect(
        find.descendant(of: header, matching: find.byType(CardFace)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: header, matching: find.byType(RecordAvatar)),
        findsNothing,
      );
      expect(
        find.descendant(of: header, matching: find.text('Maaş kartı')),
        findsOneWidget,
      );
      expect(
        // Kart yüzünde ve alt satırda.
        find.descendant(of: header, matching: find.text('Visa')),
        findsNWidgets(2),
      );
      expect(roundLabels(tester), ['Düzenle', 'Favori']);
    });

    testWidgets('Numarayı kopyala ve Son kullanma', (tester) async {
      await openCard(tester);
      await tester.tap(find.text('Numarayı kopyala'));
      await tester.pump();
      expect(clipboard.copied, ['4111111111111111']);
      await tester.tap(
        find.descendant(
          of: find.byType(DetailActionBar),
          matching: find.text('Son kullanma'),
        ),
      );
      await tester.pump();
      expect(clipboard.copied.last, CardExpiry(month: 12, year: 2099).format());
    });
  });

  group('not', () {
    testWidgets('Notu kopyala tek düğme; Düzenle ve Favori', (tester) async {
      await open(tester, AppRoutes.noteItem(loginIdHex(notes.items.first.id)));
      expect(find.byType(NoteDetailScreen), findsOneWidget);
      expect(roundLabels(tester), ['Düzenle', 'Favori']);
      final bar = find.byType(DetailActionBar);
      expect(
        find.descendant(of: bar, matching: find.bySubtype<ButtonStyleButton>()),
        findsOneWidget,
      );
      await tester.tap(find.text('Notu kopyala'));
      await tester.pump();
      expect(clipboard.copied, ['parola: kirmizi-kapi']);
      expect(
        find.descendant(
          of: find.byType(DetailHeader),
          matching: find.text('Ev Wi-Fi'),
        ),
        findsOneWidget,
      );
    });
  });

  // Son inceleme (2026-12-05): telefonda ayrıntı menünün üstünü örter;
  // eylem çubuğu menü yokken de menünün yüksekliği kadar havada duruyordu.
  for (final (kind, location) in [
    ('parola', () => AppRoutes.vaultItem(loginIdHex(logins.items.first.id))),
    ('kart', () => AppRoutes.cardItem(loginIdHex(cards.items.first.id))),
    ('not', () => AppRoutes.noteItem(loginIdHex(notes.items.first.id))),
  ]) {
    testWidgets('telefonda $kind ayrıntısının eylem çubuğu ekranın altında', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(390, 844) * 3
        ..devicePixelRatio = 3
        ..padding = const FakeViewPadding(bottom: 34 * 3);
      addTearDown(tester.view.reset);
      await open(tester, location());
      expect(find.byType(GlassNavBar).hitTestable(), findsNothing);
      final button = find.descendant(
        of: find.byType(DetailActionBar),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(tester.getRect(button.last).bottom, moreOrLessEquals(844 - 34));
    });
  }

  testWidgets('kart ayrıntısı ekran kapanınca yeni hata bırakmaz', (
    tester,
  ) async {
    await open(tester, AppRoutes.cardItem(loginIdHex(cards.items.first.id)));
    expect(find.byType(CardDetailScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
