import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_animated_items.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_card.dart';
import 'package:keykey/app/ui/kk_done_mark.dart';
import 'package:keykey/app/ui/kk_form.dart';
import 'package:keykey/app/ui/kk_group.dart';
import 'package:keykey/app/ui/kk_round_action.dart';
import 'package:keykey/app/ui/kk_secret_text.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/core/platform/document_files.dart';
import 'package:keykey/core/platform/web_links.dart';
import 'package:keykey/features/autofill/application/save_editor.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/application/login_search.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/application/vault_entries.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/card_number.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_passkey.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:keykey/features/vault/presentation/card_detail_screen.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:keykey/features/vault/presentation/login_edit_screen.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/features/vault/presentation/note_detail_screen.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/add_flow.dart';
import '../../support/detail_nav.dart';
import '../../support/fake_vault_service.dart';
import '../../support/kasa_nav.dart';

const listLoadFailed =
    'Kayıtlar okunamadı. Cihazın depolamasında geçici bir sorun olabilir.';

void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;
  late FakeLoginRepository logins;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    service = FakeVaultService(sodium);
    logins = FakeLoginRepository(
      items: [
        FakeLoginRepository.item(
          const LoginContent(
            name: 'Posta',
            username: 'ali@example.com',
            password: 'posta-parolasi',
            urls: ['https://mail.example.com'],
            folder: 'Kişisel',
          ),
          id: 1,
        ),
        FakeLoginRepository.item(
          const LoginContent(
            name: 'İş Bankası',
            username: 'ali',
            password: 'banka-parolasi',
            favorite: true,
            folder: 'Banka',
          ),
          id: 2,
        ),
        FakeLoginRepository.item(
          const LoginContent(name: 'Zeka Oyunu', password: 'oyun-parolasi'),
          id: 3,
        ),
      ],
    );
  });

  Future<void> pumpVault(WidgetTester tester) => pumpKeyKey(
    tester,
    status: VaultOpen(service.newSession()),
    service: service,
    logins: logins,
  );

  Finder cards() => find.descendant(
    of: find.byType(VaultScreen),
    matching: find.byType(KkCard),
  );

  /// Kartın başlığındaki ad; favori kayıtta başlık ad ve yıldızdan oluşur.
  String titleOf(KkCard card) => switch (card.title) {
    final Text text => text.data!,
    final Row row =>
      (row.children.whereType<Flexible>().first.child as Text).data!,
    _ => throw StateError('beklenmeyen başlık'),
  };

  List<String> visibleNames(WidgetTester tester) =>
      tester.widgetList<KkCard>(cards()).map(titleOf).toList();

  Finder searchField() => find.descendant(
    of: find.byType(VaultScreen),
    matching: find.byType(TextField),
  );

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(searchField(), query);
    await tester.pumpAndSettle();
  }

  /// Uzun formda alttaki öğeyi görünür yapıp dokunur.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Diğer işlemler'));
    await tester.pumpAndSettle();
  }

  group('liste', () {
    testWidgets('okunamazsa yükleniyorda kalmıyor, yeniden denenebiliyor', (
      tester,
    ) async {
      logins.loadErrors.add(const FileSystemException('disk'));
      await pumpVault(tester);

      expect(find.text(listLoadFailed), findsOneWidget);
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.text(listLoadFailed), findsNothing);
      expect(visibleNames(tester), contains('Posta'));
    });

    testWidgets('kart okunamazsa da liste hata gösteriyor', (tester) async {
      final cards = FakeRecordRepository<CardContent>()
        ..loadErrors.add(const FileSystemException('disk'));
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        cards: cards,
      );

      expect(find.text(listLoadFailed), findsOneWidget);
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(visibleNames(tester), contains('Posta'));
    });

    testWidgets('kayıtlar ada göre sıralı', (tester) async {
      await pumpVault(tester);

      expect(visibleNames(tester), ['İş Bankası', 'Posta', 'Zeka Oyunu']);
    });

    testWidgets('boş kasada yönlendirme var', (tester) async {
      logins = FakeLoginRepository();
      await pumpVault(tester);

      expect(find.textContaining('Henüz parola yok'), findsOneWidget);
    });

    testWidgets('Türkçe harflerle arama', (tester) async {
      await pumpVault(tester);

      await search(tester, 'is bank');
      expect(visibleNames(tester), ['İş Bankası']);

      await search(tester, 'mail.example');
      expect(visibleNames(tester), ['Posta']);

      await search(tester, 'banka-parolasi');
      expect(visibleNames(tester), isEmpty);
      expect(find.text('Eşleşen kayıt yok.'), findsOneWidget);
    });

    testWidgets('arama kutusu kayıt sayısını söylüyor', (tester) async {
      await pumpVault(tester);
      expect(
        find.descendant(
          of: searchField(),
          matching: find.text('3 parolada ara'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('boş kasada içe aktarma ve geri yükleme kısayolları', (
      tester,
    ) async {
      logins = FakeLoginRepository();
      final documents = FakeDocumentFiles();
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        documents: documents,
      );

      await tester.tap(find.widgetWithText(TextButton, 'İçe aktar'));
      await tester.pumpAndSettle();
      expect(documents.opens, 1);

      await tester.tap(find.widgetWithText(TextButton, 'Yedekten geri yükle'));
      await tester.pumpAndSettle();
      expect(documents.opens, 2);
    });

    testWidgets('boş kasadan içe aktarma bitince kasaya dönülüyor', (
      tester,
    ) async {
      logins = FakeLoginRepository();
      final documents = FakeDocumentFiles()
        ..nextOpen = DocumentOpened(
          File('test/fixtures/import/logins/bitwarden.json').readAsBytesSync(),
        );
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        documents: documents,
      );

      await tester.tap(find.widgetWithText(TextButton, 'İçe aktar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('4 kaydı ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();

      // Ayarlar sekmesine değil, başlanan kasa listesine dönülür.
      expect(find.text('Şirket'), findsOneWidget);
      expect(find.text('Basit'), findsOneWidget);
      expect(find.text('Yedekle'), findsNothing);
    });

    testWidgets('kayıt varken kısayollar yok', (tester) async {
      await pumpVault(tester);
      expect(find.text('İçe aktar'), findsNothing);
      expect(find.text('Yedekten geri yükle'), findsNothing);
    });

    testWidgets('boş kasada arama kutusu yalnızca "Ara"', (tester) async {
      logins = FakeLoginRepository();
      await pumpVault(tester);
      expect(
        find.descendant(of: searchField(), matching: find.text('Ara')),
        findsOneWidget,
      );
    });

    testWidgets('⋮: sıralama, Seç ve çöp; favori süzgeci yok', (tester) async {
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(name: 'Posta', password: 'p', favorite: true),
            id: 1,
          ),
        ],
      );
      await pumpVault(tester);
      await openVaultMenu(tester);
      for (final label in [
        'Ada göre sırala',
        'Son değişene göre sırala',
        'Seç',
        'Parola raporu',
        'Çöp kutusu',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // Favoriler Kasa'nın kendi bölümünde; klasör yoksa seçilecek klasör yok.
      expect(find.text('Favoriler'), findsNothing);
      expect(find.text('Klasör seç'), findsNothing);
      await closeVaultMenu(tester);
    });

    testWidgets('Seç toplu seçimi açar; kapatınca biter', (tester) async {
      await pumpVault(tester);
      await vaultMenuTap(tester, 'Seç');
      expect(find.text('0 seçildi'), findsOneWidget);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();
      expect(find.text('1 seçildi'), findsOneWidget);
      await tester.tap(find.byTooltip('Seçimi kapat'));
      await tester.pumpAndSettle();
      expect(find.text('1 seçildi'), findsNothing);
      expect(find.byTooltip('Diğer işlemler'), findsOneWidget);
    });

    testWidgets(
      'satırlar tek grup kutusunda; yedek ve okunamayan uyarısı yok',
      (tester) async {
        logins = FakeLoginRepository(items: logins.items, unreadableCount: 2);
        await pumpVault(tester);
        expect(
          find.descendant(
            of: find.byType(VaultScreen),
            matching: find.byKey(KkItemsView.groupKey),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('okunamadı'), findsNothing);
      },
    );

    testWidgets('klasör boşalınca süzgeç kalkıyor', (tester) async {
      await pumpVault(tester);
      await vaultMenuTap(tester, 'Klasör seç');
      await tester.tap(find.text('Banka').last);
      await tester.pumpAndSettle();
      expect(visibleNames(tester), ['İş Bankası']);
      expect(find.byKey(VaultScreen.filterKey), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(VaultScreen)),
      );
      final item = logins.items[1];
      await container
          .read(loginsControllerProvider.notifier)
          .update(item, item.content.copyWith(folder: null));
      await tester.pumpAndSettle();
      expect(find.byKey(VaultScreen.filterKey), findsNothing);
      expect(visibleNames(tester), ['İş Bankası', 'Posta', 'Zeka Oyunu']);
    });

    testWidgets('kök ekranın tepesinde sıcak ışık var', (tester) async {
      await pumpVault(tester);
      final backdrop = tester.widget<KkBackdrop>(find.byType(KkBackdrop).last);
      expect(backdrop.glow, isNotNull);
    });

    testWidgets('sıralama ve ekranlar üç nokta menüsünde', (tester) async {
      await pumpVault(tester);
      expect(find.byTooltip('Çöp kutusu'), findsNothing);
      expect(find.byTooltip('Sırala'), findsNothing);

      await openMenu(tester);
      await tester.tap(find.text('Son değişene göre sırala'));
      await tester.pumpAndSettle();
      expect(visibleNames(tester).first, isNot('İş Bankası'));

      await openMenu(tester);
      final checked = find.descendant(
        of: find.ancestor(
          of: find.text('Son değişene göre sırala'),
          matching: find.byType(InkWell),
        ),
        matching: find.byIcon(Icons.check_rounded),
      );
      expect(checked, findsOneWidget);
      await tester.tap(find.text('Çöp kutusu'));
      await tester.pumpAndSettle();
      expect(find.text('Çöp kutusu boş.'), findsOneWidget);
    });

    testWidgets('sıralama seçimi ayarlara yazılıyor ve sonra kullanılıyor', (
      tester,
    ) async {
      final settings = FakeSettingsRepository();
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        settings: settings,
      );
      final byName = visibleNames(tester);
      await openMenu(tester);
      await tester.tap(find.text('Son değişene göre sırala'));
      await tester.pumpAndSettle();
      final byRecent = visibleNames(tester);
      expect(byRecent, isNot(byName));
      expect(settings.settings.vaultSort, LoginSort.recentlyUpdated);

      // Kilit kasa ekranını yeniden kurar; seçim ayardan gelir. Araya başka
      // bir ağaç konur ki ekranın durumu taşınmasın.
      await tester.pumpWidget(const SizedBox());
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        settings: settings,
      );
      expect(visibleNames(tester), byRecent);
    });

    testWidgets('listeden parola kopyalanıyor, kayıt açılmıyor', (
      tester,
    ) async {
      final clipboard = RecordingClipboard();
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        clipboard: clipboard,
      );
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(KkCard, 'Posta'),
          matching: find.byTooltip('Parolayı kopyala'),
        ),
      );
      await tester.pumpAndSettle();
      expect(clipboard.copied, ['posta-parolasi']);
      expect(
        find.text('Kopyalandı. Pano 30 saniye sonra temizlenecek.'),
        findsOneWidget,
      );
      expect(find.byType(VaultScreen), findsOneWidget);
      expect(find.text('Kullanıcı adı'), findsNothing);
    });

    testWidgets('parolası boş kayıtta kopyala düğmesi yok', (tester) async {
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(const LoginContent(name: 'Boş'), id: 1),
        ],
      );
      await pumpVault(tester);
      expect(find.byTooltip('Parolayı kopyala'), findsNothing);
    });

    testWidgets('favori kayıtta "Favori" etiketi okunuyor', (tester) async {
      await pumpVault(tester);
      final handle = tester.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp('Favori')), findsWidgets);
      handle.dispose();
    });

    testWidgets('klasörler süzülüyor, süzgeç kaldırılıyor', (tester) async {
      await pumpVault(tester);

      await vaultMenuTap(tester, 'Klasör seç');
      await tester.tap(find.text('Kişisel').last);
      await tester.pumpAndSettle();
      expect(visibleNames(tester), ['Posta']);
      expect(
        find.descendant(
          of: find.byKey(VaultScreen.filterKey),
          matching: find.text('Kişisel'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Süzgeci kaldır'));
      await tester.pumpAndSettle();
      expect(visibleNames(tester), ['İş Bankası', 'Posta', 'Zeka Oyunu']);
    });

    testWidgets('kayıt kartları aynı boyda, kullanıcı adı olmasa da', (
      tester,
    ) async {
      await pumpVault(tester);

      final heights = tester
          .widgetList(cards())
          .map((w) => tester.getSize(find.byWidget(w)).height)
          .toSet();
      expect(heights, {64.0});
    });

    // Telefon denemesi 4-5: arama kutusu listeyle kayar, gidince üst
    // çubukta simge olur; başlık çubukta sabit durur.
    testWidgets('arama kutusu listeyle kayar, gidince çubukta simge olur', (
      tester,
    ) async {
      logins = FakeLoginRepository(
        items: [
          for (var i = 0; i < 30; i++)
            FakeLoginRepository.item(
              LoginContent(name: 'Kayıt $i', password: 'p$i'),
              id: 10 + i,
            ),
        ],
      );
      await pumpVault(tester);
      final bar = find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Parolalar'),
      );
      final searchIcon = find.descendant(
        of: find.byType(VaultScreen),
        matching: find.byTooltip('Ara'),
      );
      expect(bar, findsOneWidget);
      expect(searchIcon, findsNothing);
      final titleRect = tester.getRect(bar);
      final searchTop = tester.getTopLeft(searchField()).dy;

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -30));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(searchField()).dy, lessThan(searchTop - 5));
      expect(tester.getRect(bar), titleRect);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(searchIcon, findsOneWidget);
      expect(tester.getRect(bar), titleRect);

      await tester.tap(searchIcon);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(searchField()).dy, closeTo(searchTop, 1));
      expect(
        tester.widget<TextField>(searchField()).focusNode?.hasFocus,
        isTrue,
      );
    });

    testWidgets('son kart alt menünün altında kalmayacak kadar boşluk var', (
      tester,
    ) async {
      await pumpVault(tester);

      final list = tester.widget<KkItemsView<VaultEntry>>(
        find.descendant(
          of: find.byType(VaultScreen),
          matching: find.byType(KkItemsView<VaultEntry>),
        ),
      );
      expect(list.padding.bottom, greaterThanOrEqualTo(kNavClearance));
    });
  });

  group('ayrıntı', () {
    Future<void> openPosta(WidgetTester tester) async {
      await pumpVault(tester);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();
    }

    testWidgets('ayrıntı ekranı geçişle açılır, geri geçişle kapanır', (
      tester,
    ) async {
      await pumpVault(tester);
      await tester.tap(find.text('Posta'));
      await tester.pump();
      await tester.pump();
      final route = ModalRoute.of(
        tester.element(find.byType(LoginDetailScreen)),
      )!;
      expect(route, isA<PageRoute<dynamic>>());
      expect(
        (route as PageRoute).transitionDuration,
        greaterThan(Duration.zero),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(route.animation!.status, AnimationStatus.forward);
      await tester.pumpAndSettle();
      expect(route.animation!.status, AnimationStatus.completed);
    });

    testWidgets('parola varsayılan olarak gizli', (tester) async {
      await openPosta(tester);

      expect(find.text('ali@example.com'), findsOneWidget);
      expect(find.text('posta-parolasi'), findsNothing);

      await showAboveDetailBar(tester, find.byTooltip('Göster'));
      await tester.tap(find.byTooltip('Göster'));
      await tester.pump();
      // Karakterler sırayla açılır (madde 3.1).
      await tester.pump(KkSecretText.maxTotal);
      expect(find.text('posta-parolasi'), findsOneWidget);
    });

    testWidgets('kilitlenince ayrıntı kapanıyor, dönülemiyor', (tester) async {
      await openPosta(tester);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('Tekrar hoş geldin'), findsOneWidget);
      expect(find.text('ali@example.com'), findsNothing);

      final idHex = loginIdHex(logins.items.first.id);
      GoRouter.of(tester.element(find.text('Tekrar hoş geldin')))
          .go(AppRoutes.vaultItem(idHex));
      await tester.pumpAndSettle();
      expect(find.text('Tekrar hoş geldin'), findsOneWidget);
    });

    testWidgets('web adresi tarayıcıda açılıyor', (tester) async {
      final links = RecordingWebLinks();
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(
              name: 'Banka',
              password: 'p',
              urls: ['banka.example/giris', 'androidapp://com.banka'],
            ),
            id: 1,
          ),
        ],
      );
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        extraOverrides: [webLinksProvider.overrideWithValue(links)],
      );
      await tester.tap(find.text('Banka'));
      await tester.pumpAndSettle();

      // Uygulama bağlantısı web sayfası değil; onun için düğme yok.
      expect(find.byTooltip('Siteyi aç'), findsOneWidget);
      await showAboveDetailBar(tester, find.byTooltip('Siteyi aç'));
      await tester.tap(find.byTooltip('Siteyi aç'));
      await tester.pumpAndSettle();
      expect(links.opened, [Uri.parse('https://banka.example/giris')]);
    });

    testWidgets('tarayıcı yoksa söyleniyor', (tester) async {
      final links = RecordingWebLinks()..result = false;
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(
              name: 'Banka',
              password: 'p',
              urls: ['https://banka.example'],
            ),
            id: 1,
          ),
        ],
      );
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        extraOverrides: [webLinksProvider.overrideWithValue(links)],
      );
      await tester.tap(find.text('Banka'));
      await tester.pumpAndSettle();
      // Yukarıdaki yuvarlak "Siteyi aç" eylemi.
      await tester.tap(find.widgetWithText(KkRoundAction, 'Siteyi aç'));
      await tester.pump();

      expect(
        find.text('Bu adresi açacak bir tarayıcı bulunamadı.'),
        findsOneWidget,
      );
    });

    testWidgets('giriş alanları bir kutuda; özel alanlar ve not başlıklı', (
      tester,
    ) async {
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(
              name: 'Dolu',
              username: 'ali',
              password: 'p',
              urls: ['https://a.example'],
              folder: 'İş',
              notes: 'bir not',
              customFields: [LoginCustomField(name: 'PIN', value: '1234')],
            ),
            id: 1,
          ),
        ],
      );
      await pumpVault(tester);
      await tester.tap(find.text('Dolu'));
      await tester.pumpAndSettle();

      Element groupOf(String label) => tester.element(
        find
            .ancestor(of: find.text(label), matching: find.byType(KkGroup))
            .first,
      );
      final access = groupOf('Kullanıcı adı');
      expect(groupOf('Parola'), same(access));
      expect(groupOf('Web adresi'), same(access));
      final accessWidget = access.widget;
      await tester.scrollUntilVisible(
        find.textContaining('İş klasöründe · '),
        200,
        scrollable: find
            .descendant(
              of: find.byType(LoginDetailScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final custom = groupOf('PIN');
      expect(custom, isNot(same(access)));
      expect(groupOf('bir not'), isNot(same(custom)));
      expect(find.text('Özel alanlar'), findsOneWidget);
      // Klasör alan değil, en alttaki satırda.
      expect(find.textContaining('İş klasöründe · '), findsOneWidget);
      // İlk kutuda üç satır: iki ayraç.
      expect(
        find.descendant(
          of: find.byWidget(accessWidget),
          matching: find.byType(Divider),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('alan silinince açılmış değer sonraki gizli alana geçmiyor', (
      tester,
    ) async {
      const content = LoginContent(
        name: 'Kart',
        customFields: [
          LoginCustomField(name: 'PIN', value: '1234', hidden: true),
          LoginCustomField(name: 'CVV', value: '987', hidden: true),
        ],
      );
      final item = FakeLoginRepository.item(content, id: 1);
      logins = FakeLoginRepository(items: [item]);
      await pumpVault(tester);
      await tester.tap(find.text('Kart'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Göster').first);
      await tester.pumpAndSettle();
      expect(find.text('1234'), findsOneWidget);

      // Düzenleme ekranında PIN silinip kaydedilmiş gibi.
      final container = ProviderScope.containerOf(
        tester.element(find.text('CVV')),
      );
      await container
          .read(loginsControllerProvider.notifier)
          .update(
            item,
            const LoginContent(
              name: 'Kart',
              customFields: [
                LoginCustomField(name: 'CVV', value: '987', hidden: true),
              ],
            ),
          );
      await tester.pumpAndSettle();

      expect(find.text('PIN'), findsNothing);
      expect(find.text('987'), findsNothing);
      expect(find.byTooltip('Göster'), findsOneWidget);
    });

    testWidgets('gizli değer kopyalanabiliyor, süre bildiriliyor', (
      tester,
    ) async {
      final clipboard = RecordingClipboard();
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        clipboard: clipboard,
      );
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();

      final passwordTile = find
          .ancestor(of: find.text('Parola'), matching: find.byType(ListTile))
          .first;
      await showAboveDetailBar(tester, passwordTile);
      await tester.tap(
        find.descendant(
          of: passwordTile,
          matching: find.byTooltip('Kopyala: Parola'),
        ),
      );
      await tester.pump();

      expect(clipboard.copied, ['posta-parolasi']);
      // Ekran okuyucu her düğmenin hangi alanı kopyaladığını söyler.
      expect(find.byTooltip('Kopyala: Kullanıcı adı'), findsOneWidget);
      expect(find.byTooltip('Kopyala'), findsNothing);
      expect(find.text('posta-parolasi'), findsNothing);
      expect(
        find.textContaining('30 saniye sonra temizlenecek'),
        findsOneWidget,
      );
    });

    testWidgets('üstte simge kutusu, ad ve site; altta son değişiklik', (
      tester,
    ) async {
      await openPosta(tester);
      final idHex = loginIdHex(logins.items.first.id);
      final hero = tester.widget<Hero>(
        find.descendant(
          of: find.byType(LoginDetailScreen),
          matching: find.byType(Hero),
        ),
      );
      expect(hero.tag, loginAvatarHeroTag(idHex));
      expect(find.textContaining('Son değişiklik: '), findsOneWidget);
      // Başlık çubuğunda ad yok; ad simge kutusunun altında.
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Posta')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(LoginDetailScreen),
          matching: find.text('Posta'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('onay işareti sürerken geri: yalnızca form kapanır', (
      tester,
    ) async {
      await openPosta(tester);
      await tester.tap(find.widgetWithText(KkRoundAction, 'Düzenle'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Posta 2');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (find.byType(KkDoneMark).evaluate().isNotEmpty) break;
      }
      expect(find.byType(KkDoneMark), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(LoginEditScreen), findsNothing);
      expect(find.byType(LoginDetailScreen), findsOneWidget);
    });

    testWidgets('ayrıntı ve "Düzenle" formu menünün üstünü örter', (
      tester,
    ) async {
      await openPosta(tester);
      expect(find.byType(GlassNavBar), findsNothing);
      await tester.tap(find.widgetWithText(KkRoundAction, 'Düzenle'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginEditScreen), findsOneWidget);
      expect(find.byType(GlassNavBar), findsNothing);
    });
  });

  group('ekleme ve düzenleme', () {
    // Zen'in kaydetme şeridinden "Düzenle" (Faz 9).
    testWidgets('kaydetme şeridinden yeni kayıt taslakla açılır', (
      tester,
    ) async {
      await pumpVault(tester);
      ProviderScope.containerOf(tester.element(find.byType(VaultScreen)))
          .read(saveEditorProvider.notifier)
          .request(
            const SaveEditRequest(
              LoginContent(
                name: 'gitlab.com',
                username: 'yeni',
                password: 'yeni-parola',
                urls: ['https://gitlab.com'],
              ),
            ),
          );
      await tester.pumpAndSettle();
      expect(find.byType(LoginEditScreen), findsOneWidget);
      expect(find.widgetWithText(TextField, 'gitlab.com'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'yeni'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'https://gitlab.com'),
        findsOneWidget,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LoginEditScreen)),
      );
      expect(container.read(saveEditorProvider), isNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      final saved = logins.items.firstWhere(
        (i) => i.content.name == 'gitlab.com',
      );
      expect(saved.content.password, 'yeni-parola');
    });

    testWidgets('kaydetme şeridinden güncelleme kaydın ekranında, yeni '
        'şifreyle', (tester) async {
      await pumpVault(tester);
      final posta = logins.items.first;
      ProviderScope.containerOf(tester.element(find.byType(VaultScreen)))
          .read(saveEditorProvider.notifier)
          .request(
            SaveEditRequest(
              posta.content.copyWith(password: 'yeni-parola'),
              existingId: posta.id,
            ),
          );
      await tester.pumpAndSettle();
      expect(find.byType(LoginEditScreen), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(
        logins.items
            .firstWhere((i) => i.content.name == 'Posta')
            .content
            .password,
        'yeni-parola',
      );
      expect(
        logins.items.where((i) => i.content.name == 'Posta'),
        hasLength(1),
      );
    });

    testWidgets('yeni kayıt ekleniyor ve listede görünüyor', (tester) async {
      await pumpVault(tester);

      await openAddPassword(tester);
      final save = find.widgetWithText(FilledButton, 'Kaydet');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Yeni Site');
      await tester.enterText(
        find.widgetWithText(TextField, 'Kullanıcı adı'),
        'veli',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Parola'),
        'yeni-parola',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Web adresi'),
        'https://yeni.example.com',
      );
      await tester.pump();
      await tester.tap(save);
      await tester.pumpAndSettle();

      final added = logins.items.last.content;
      expect(added.name, 'Yeni Site');
      expect(added.username, 'veli');
      expect(added.password, 'yeni-parola');
      expect(added.urls, ['https://yeni.example.com']);
      expect(visibleNames(tester), contains('Yeni Site'));
    });

    testWidgets('kaydedince onay işareti, çift basış tek kayıt, ekran '
        'kapanır ve kart listede bir kez parlar', (tester) async {
      await pumpVault(tester);
      final before = logins.items.length;
      await openAddPassword(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Yeni Site');
      await tester.pump();
      final save = find.widgetWithText(FilledButton, 'Kaydet');
      await tester.tap(save);
      await tester.tap(save);

      var sawDone = false;
      var maxFlash = 0.0;
      final flash = find.descendant(
        of: find.widgetWithText(KkCard, 'Yeni Site'),
        matching: find.byKey(KkCard.flashKey),
      );
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        if (find.byType(KkDoneMark).evaluate().isNotEmpty) sawDone = true;
        if (flash.evaluate().isNotEmpty) {
          final box = tester.widget<DecoratedBox>(flash);
          final alpha = (box.decoration as BoxDecoration).color!.a;
          if (alpha > maxFlash) maxFlash = alpha;
        }
      }
      await tester.pumpAndSettle();

      expect(sawDone, isTrue);
      expect(logins.items, hasLength(before + 1));
      expect(find.byType(LoginEditScreen), findsNothing);
      expect(maxFlash, greaterThan(0.05));
    });

    testWidgets('yeni kayıtta yalnızca dört temel alan', (tester) async {
      await pumpVault(tester);
      await openAddPassword(tester);
      for (final label in ['Ad', 'Kullanıcı adı', 'Parola', 'Web adresi']) {
        expect(find.widgetWithText(TextField, label), findsOneWidget);
      }
      expect(find.widgetWithText(TextField, 'Klasör'), findsNothing);
      expect(find.widgetWithText(TextField, 'Notlar'), findsNothing);
      expect(find.text('Daha fazla seçenek'), findsOneWidget);
      expect(find.byType(GlassNavBar), findsNothing);
    });

    testWidgets('"Not" yongası not alanını ekler ve odaklar', (tester) async {
      await pumpVault(tester);
      await openAddPassword(tester);
      await tapVisible(tester, find.text('Daha fazla seçenek'));
      await tapVisible(tester, find.widgetWithText(ActionChip, 'Not'));

      final notes = find.widgetWithText(TextField, 'Notlar');
      expect(notes, findsOneWidget);
      final editable = tester.widget<EditableText>(
        find.descendant(of: notes, matching: find.byType(EditableText)),
      );
      expect(editable.focusNode.hasFocus, isTrue);
      expect(find.widgetWithText(ActionChip, 'Not'), findsNothing);
    });

    testWidgets('klasör kutusu var olan klasörleri öneriyor', (tester) async {
      await pumpVault(tester);
      await openAddPassword(tester);
      await tapVisible(tester, find.text('Daha fazla seçenek'));
      await tapVisible(tester, find.widgetWithText(ActionChip, 'Klasör'));

      final suggestions = find.byKey(const Key('folder-suggestions'));
      expect(
        find.descendant(of: suggestions, matching: find.text('Banka')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: suggestions, matching: find.text('Kişisel')),
        findsOneWidget,
      );

      await tester.enterText(find.widgetWithText(TextField, 'Klasör'), 'ki');
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: suggestions, matching: find.text('Banka')),
        findsNothing,
      );
      await tapVisible(
        tester,
        find.descendant(of: suggestions, matching: find.text('Kişisel')),
      );
      final field = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Klasör'),
      );
      expect(field.controller?.text, 'Kişisel');
      // Tam eşleşen klasör yeniden önerilmez.
      expect(suggestions, findsNothing);
    });

    testWidgets('tek kayıttaki klasörün harf büyüklüğü düzeltilebiliyor', (
      tester,
    ) async {
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(name: 'Tek', password: 'p', folder: 'is'),
            id: 1,
          ),
        ],
      );
      await pumpVault(tester);
      await tester.tap(find.text('Tek'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(KkRoundAction, 'Düzenle'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Klasör'), 'İş');
      await tester.pumpAndSettle();
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Kaydet'));

      expect(logins.items.single.content.folder, 'İş');
    });

    testWidgets(
      'liste yeniden okunduktan sonra da harf büyüklüğü düzeltiliyor',
      (tester) async {
        const content = LoginContent(name: 'Tek', password: 'p', folder: 'is');
        logins = FakeLoginRepository(
          items: [FakeLoginRepository.item(content, id: 1)],
        );
        await pumpVault(tester);
        await tester.tap(find.text('Tek'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(KkRoundAction, 'Düzenle'));
        await tester.pumpAndSettle();
        // Senkron ya da öne gelme listeyi yeniden okudu: kimlik aynı baytlar,
        // yeni bir nesne.
        logins.items[0] = FakeLoginRepository.item(content, id: 1);
        await ProviderScope.containerOf(
          tester.element(find.byType(LoginEditScreen)),
        ).read(loginsControllerProvider.notifier).reload();
        await tester.pumpAndSettle();

        await tester.enterText(find.widgetWithText(TextField, 'Klasör'), 'İş');
        await tester.pumpAndSettle();
        await tapVisible(tester, find.widgetWithText(FilledButton, 'Kaydet'));

        expect(logins.items.single.content.folder, 'İş');
      },
    );

    testWidgets('harf büyüklüğü farklı klasör adı var olana bağlanıyor', (
      tester,
    ) async {
      await pumpVault(tester);
      await openAddPassword(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Yeni');
      await tester.enterText(find.widgetWithText(TextField, 'Parola'), 'p');
      await tapVisible(tester, find.text('Daha fazla seçenek'));
      await tapVisible(tester, find.widgetWithText(ActionChip, 'Klasör'));
      await tester.enterText(find.widgetWithText(TextField, 'Klasör'), 'BANKA');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();

      expect(logins.items.last.content.folder, 'Banka');
    });

    testWidgets('"Başka site" iki kez: üç adres alanı', (tester) async {
      await pumpVault(tester);
      await openAddPassword(tester);
      await tapVisible(tester, find.text('Daha fazla seçenek'));
      await tapVisible(tester, find.widgetWithText(ActionChip, 'Başka site'));
      await tapVisible(tester, find.widgetWithText(ActionChip, 'Başka site'));
      expect(find.widgetWithText(TextField, 'Web adresi'), findsNWidgets(3));
    });

    testWidgets('düzenlemede dolu ek alanlar doğrudan görünür', (tester) async {
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(
              name: 'Dolu',
              password: 'p',
              urls: ['https://a.example', 'https://b.example'],
              folder: 'İş',
              notes: 'bir not',
              customFields: [LoginCustomField(name: 'PIN', value: '1234')],
            ),
            id: 1,
          ),
        ],
      );
      await pumpVault(tester);
      await tester.tap(find.text('Dolu'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(KkRoundAction, 'Düzenle'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextField, 'Klasör'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Notlar'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Web adresi'), findsNWidgets(2));
      expect(find.text('PIN'), findsOneWidget);

      await tapVisible(tester, find.text('Daha fazla seçenek'));
      expect(find.widgetWithText(ActionChip, 'Klasör'), findsNothing);
      expect(find.widgetWithText(ActionChip, 'Not'), findsNothing);
      expect(find.widgetWithText(ActionChip, 'Özel alan'), findsOneWidget);
    });

    testWidgets('dolu notu kaldırmak sorulur ve boş kaydedilir', (
      tester,
    ) async {
      logins = FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(name: 'Notlu', password: 'p', notes: 'gizli'),
            id: 1,
          ),
        ],
      );
      await pumpVault(tester);
      await tester.tap(find.text('Notlu'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(KkRoundAction, 'Düzenle'));
      await tester.pumpAndSettle();

      final notesCard = find.ancestor(
        of: find.widgetWithText(TextField, 'Notlar'),
        matching: find.byType(KkFieldCard),
      );
      await tester.tap(
        find.descendant(
          of: notesCard,
          matching: find.byTooltip('Alanı kaldır'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Notlar'), findsNothing);

      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      expect(find.text('Değişiklikler silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Düzenlemeye devam et'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();
      expect(logins.items.first.content.notes, '');
    });

    testWidgets('"Kaydet" altta ve klavyenin üstünde', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpVault(tester);
      await openAddPassword(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final save = tester.getRect(find.widgetWithText(FilledButton, 'Kaydet'));
      expect(save.bottom, lessThanOrEqualTo(800 - 300));
    });

    testWidgets('form kutularında klavye öğrenmesi kapalı', (tester) async {
      await pumpVault(tester);
      await openAddPassword(tester);

      final fields = tester.widgetList<TextField>(find.byType(TextField));
      expect(fields.length, greaterThanOrEqualTo(4));
      for (final field in fields) {
        expect(field.enableIMEPersonalizedLearning, isFalse);
        expect(field.autocorrect, isFalse);
        expect(field.enableSuggestions, isFalse);
      }
    });

    testWidgets('parola değişince eskisi geçmişte', (tester) async {
      await pumpVault(tester);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(KkRoundAction, 'Düzenle'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Parola'),
        'degisen-parola',
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();

      final content = logins.items.first.content;
      expect(content.password, 'degisen-parola');
      expect(content.passwordHistory.single.password, 'posta-parolasi');
      expect(find.text('Parola geçmişi (1)'), findsOneWidget);
    });

    testWidgets('kayıt sürerken kilitlenirse hata çıkmıyor', (tester) async {
      final gate = logins.writeGate = Completer<void>();
      await pumpVault(tester);
      await openAddPassword(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Yeni');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pump();
      ProviderScope.containerOf(tester.element(find.byType(LoginEditScreen)))
          .read(vaultControllerProvider.notifier)
          .lock();
      await tester.pumpAndSettle();

      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    // Masaüstünde fareyle Kaydet'e basınca odak kutuda kalıyordu; kayıt ve
    // onay işareti sürerken yazılanlar kaydedilmeden form kapanıyordu.
    testWidgets('kayıt sürerken alanlara yazılamıyor', (tester) async {
      final gate = logins.writeGate = Completer<void>();
      await pumpVault(tester);
      await openAddPassword(tester);
      final name = find.widgetWithText(TextField, 'Ad');
      await tester.enterText(name, 'Yeni');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pump();

      final focused = FocusManager.instance.primaryFocus?.context;
      expect(focused?.findAncestorStateOfType<EditableTextState>(), isNull);
      await tester.tap(name, warnIfMissed: false);
      await tester.pump();
      final after = FocusManager.instance.primaryFocus?.context;
      expect(after?.findAncestorStateOfType<EditableTextState>(), isNull);

      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('kaydedilmeden çıkarken onay isteniyor', (tester) async {
      await pumpVault(tester);
      await openAddPassword(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Yarım');
      await tester.pump();

      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      expect(find.text('Değişiklikler silinsin mi?'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);

      await tester.tap(find.text('Düzenlemeye devam et'));
      await tester.pumpAndSettle();
      expect(find.text('Yeni parola'), findsOneWidget);

      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Değişiklikleri at'));
      await tester.pumpAndSettle();
      expect(find.byType(VaultScreen), findsOneWidget);
      expect(
        logins.items.map((item) => item.content.name),
        isNot(contains('Yarım')),
      );
    });
  });

  group('bağlı uygulamalar', () {
    final app = LoginApp(
      packageName: 'com.example.posta',
      certsSha256: ['ab' * 32],
    );

    setUp(() {
      logins.items[0] = FakeLoginRepository.item(
        logins.items[0].content.copyWith(apps: [app]),
        id: 1,
      );
    });

    Future<void> openEdit(WidgetTester tester) async {
      await pumpVault(tester);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(KkRoundAction, 'Düzenle'));
      await tester.pumpAndSettle();
    }

    testWidgets('listede bağlı uygulamanın simgesi, diğerlerinde baş harf', (
      tester,
    ) async {
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: logins,
        packages: FakeAppPackages(installed: {'com.example.posta'}),
      );

      Finder inCard(String name, Finder matching) => find.descendant(
        of: find.widgetWithText(KkCard, name),
        matching: matching,
      );
      expect(inCard('Posta', find.byType(Image)), findsOneWidget);
      expect(inCard('İş Bankası', find.text('İ')), findsOneWidget);
      expect(inCard('İş Bankası', find.byType(Image)), findsNothing);
      expect(inCard('Posta', find.byType(CircleAvatar)), findsNothing);
    });

    testWidgets('ayrıntıda görünüyor', (tester) async {
      await pumpVault(tester);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();

      expect(find.text('Uygulama'), findsOneWidget);
      expect(find.text('com.example.posta'), findsOneWidget);
    });

    testWidgets('düzenlemede imzasıyla görünüyor ve korunuyor', (tester) async {
      await openEdit(tester);
      expect(find.text('com.example.posta'), findsOneWidget);
      expect(find.text('İmza AB:AB:AB:AB:AB:AB:AB:AB…'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'E-posta');
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();

      expect(logins.items.first.content.name, 'E-posta');
      expect(logins.items.first.content.apps, [app]);
    });

    testWidgets('düzenlemede kaldırılabiliyor', (tester) async {
      await openEdit(tester);

      await tester.tap(find.byTooltip('Uygulamayı kaldır'));
      await tester.pump();
      expect(find.text('com.example.posta'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
      await tester.pumpAndSettle();

      final content = logins.items.first.content;
      expect(content.apps, isEmpty);
      expect(content.urls, ['https://mail.example.com']);
    });
  });

  group("passkey'ler", () {
    LoginPasskey passkey(int id, String user, {String rpId = 'github.com'}) =>
        LoginPasskey(
          credentialId: Uint8List.fromList(List.filled(16, id)),
          rpId: rpId,
          userHandle: utf8.encode(user),
          userName: user,
          userDisplayName: user,
          privateKey: Uint8List.fromList([id]),
          createdAt: DateTime.utc(2026, 3, 5, 12),
        );

    setUp(() {
      logins.items[0] = FakeLoginRepository.item(
        logins.items[0].content.copyWith(
          passkeys: [
            passkey(1, 'furkan'),
            passkey(2, 'keykey', rpId: 'example.com'),
          ],
        ),
        id: 1,
      );
    });

    Future<void> openDetail(WidgetTester tester) async {
      await pumpVault(tester);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();
    }

    Future<void> tapDelete(WidgetTester tester, String site) async {
      final button = find.descendant(
        of: find.ancestor(
          of: find.textContaining(site),
          matching: find.byType(ListTile),
        ),
        matching: find.byTooltip("Passkey'i sil"),
      );
      await tapVisible(tester, button);
    }

    testWidgets('ayrıntıda site, kullanıcı adı ve tarih görünüyor', (
      tester,
    ) async {
      await openDetail(tester);

      expect(find.text('Passkey'), findsNWidgets(2));
      expect(find.textContaining('github.com · furkan'), findsOneWidget);
      expect(find.textContaining('example.com · keykey'), findsOneWidget);
      expect(find.textContaining('Oluşturuldu: 5 Mar 2026'), findsNWidgets(2));
    });

    testWidgets('silme onaylanınca passkey kayıttan çıkıyor', (tester) async {
      await openDetail(tester);
      await tapDelete(tester, 'github.com');

      expect(find.text('Passkey silinsin mi?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await tester.pumpAndSettle();

      final content = logins.items.first.content;
      expect(content.passkeys.map((p) => p.userName), ['keykey']);
      expect(content.password, 'posta-parolasi');
      expect(find.textContaining('github.com · furkan'), findsNothing);
      expect(find.text('Passkey silindi.'), findsOneWidget);
    });

    testWidgets('vazgeçilince passkey kalıyor', (tester) async {
      await openDetail(tester);
      await tapDelete(tester, 'github.com');

      await tester.tap(find.widgetWithText(TextButton, 'Vazgeç'));
      await tester.pumpAndSettle();

      expect(logins.items.first.content.passkeys, hasLength(2));
      expect(find.textContaining('github.com · furkan'), findsOneWidget);
    });

    testWidgets('silme yazılamazsa söyleniyor, passkey kalıyor', (
      tester,
    ) async {
      logins.metadataError = const FileSystemException('disk');
      await openDetail(tester);
      await tapDelete(tester, 'github.com');
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await tester.pumpAndSettle();

      expect(find.text('Değişiklik kaydedilemedi. Yeniden dene.'), findsOne);
      expect(logins.items.first.content.passkeys, hasLength(2));
    });

    testWidgets("listede yalnızca passkey'li kayıtta anahtar simgesi var", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpVault(tester);

      Finder mark(String name) => find.descendant(
        of: find.widgetWithText(KkCard, name),
        matching: find.byIcon(Icons.key_rounded),
      );
      expect(mark('Posta'), findsOneWidget);
      expect(mark('Zeka Oyunu'), findsNothing);
      expect(visibleNames(tester), contains('Posta'));
      expect(find.bySemanticsLabel(RegExp('Passkey var')), findsOneWidget);
      semantics.dispose();
    });
  });

  group('çöp kutusu', () {
    Future<void> trashPosta(WidgetTester tester) async {
      await pumpVault(tester);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Diğer işlemler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Çöp kutusuna taşı'));
      await tester.pumpAndSettle();
    }

    testWidgets('taşınan kayıt listeden çıkıyor, geri alınabiliyor', (
      tester,
    ) async {
      await trashPosta(tester);

      expect(visibleNames(tester), isNot(contains('Posta')));
      expect(logins.items.first.content.isTrashed, isTrue);

      await tester.tap(find.text('Geri al'));
      await tester.pumpAndSettle();
      expect(logins.items.first.content.isTrashed, isFalse);
      expect(visibleNames(tester), contains('Posta'));
    });

    testWidgets('çöpe taşıma yazılamazsa ayrıntıda kalınıp söyleniyor', (
      tester,
    ) async {
      logins.metadataError = const FileSystemException('disk');
      await trashPosta(tester);

      expect(find.text('Değişiklik kaydedilemedi. Yeniden dene.'), findsOne);
      expect(find.text('Geri al'), findsNothing);
      expect(find.text('ali@example.com'), findsOneWidget);
      expect(logins.items.first.content.isTrashed, isFalse);
    });

    testWidgets('favori yazılamazsa söyleniyor', (tester) async {
      logins.metadataError = const FileSystemException('disk');
      await pumpVault(tester);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(KkRoundAction, 'Favori'));
      await tester.pumpAndSettle();

      expect(find.text('Değişiklik kaydedilemedi. Yeniden dene.'), findsOne);
      expect(logins.items.first.content.favorite, isFalse);
    });

    testWidgets('çöp kutusundan geri alınıyor', (tester) async {
      await trashPosta(tester);
      hideKkSnack();
      await tester.pumpAndSettle();

      await openMenu(tester);
      await tester.tap(find.text('Çöp kutusu'));
      await tester.pumpAndSettle();
      expect(find.text('Posta'), findsOneWidget);

      await tester.tap(find.byTooltip('Geri yükle'));
      await tester.pumpAndSettle();
      expect(find.text('Çöp kutusu boş.'), findsOneWidget);
      expect(logins.items.first.content.isTrashed, isFalse);
    });

    testWidgets('kalıcı silme onay istiyor', (tester) async {
      await trashPosta(tester);
      await openMenu(tester);
      await tester.tap(find.text('Çöp kutusu'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Kalıcı olarak sil'));
      await tester.pumpAndSettle();
      expect(find.text('Kalıcı olarak silinsin mi?'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(logins.items, hasLength(3));

      await tester.tap(find.byTooltip('Kalıcı olarak sil'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Kalıcı olarak sil'));
      await tester.pumpAndSettle();
      expect(logins.items, hasLength(2));
      expect(find.text('Çöp kutusu boş.'), findsOneWidget);
    });
  });

  group('çöp kutusunun tamamı', () {
    Future<void> openTrashWithAll(WidgetTester tester) async {
      final trashedAt = DateTime.utc(2026, 11, 10);
      logins = FakeLoginRepository(
        items: [
          for (final (i, name) in ['Posta', 'Banka', 'Oyun'].indexed)
            FakeLoginRepository.item(
              LoginContent(name: name, password: 'p$i', trashedAt: trashedAt),
              id: i + 1,
            ),
        ],
      );
      await pumpVault(tester);
      await openMenu(tester);
      await tester.tap(find.text('Çöp kutusu'));
      await tester.pumpAndSettle();
    }

    Future<void> openTrashMenu(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Diğer işlemler'));
      await tester.pumpAndSettle();
    }

    testWidgets('hepsi tek dokunuşla geri yükleniyor', (tester) async {
      await openTrashWithAll(tester);
      await openTrashMenu(tester);
      await tester.tap(find.text('Tümünü geri yükle'));
      await tester.pumpAndSettle();

      expect(find.text('Çöp kutusu boş.'), findsOneWidget);
      expect(logins.items.where((i) => i.content.isTrashed), isEmpty);
      expect(logins.items, hasLength(3));
    });

    testWidgets('boşaltma onay istiyor, onaylanınca hepsi siliniyor', (
      tester,
    ) async {
      await openTrashWithAll(tester);
      await openTrashMenu(tester);
      await tester.tap(find.text('Çöpü boşalt'));
      await tester.pumpAndSettle();
      expect(find.text('Çöp kutusu boşaltılsın mı?'), findsOneWidget);
      expect(
        find.text('3 kayıt kalıcı olarak silinecek ve geri getirilemeyecek.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(logins.items, hasLength(3));

      await openTrashMenu(tester);
      await tester.tap(find.text('Çöpü boşalt'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Boşalt'));
      await tester.pumpAndSettle();
      expect(logins.items, isEmpty);
      expect(find.text('Çöp kutusu boş.'), findsOneWidget);
    });

    testWidgets('boşaltırken ekrandan çıkılsa da hepsi siliniyor', (
      tester,
    ) async {
      await openTrashWithAll(tester);
      final gate = logins.deleteGate = Completer<void>();
      await openTrashMenu(tester);
      await tester.tap(find.text('Çöpü boşalt'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Boşalt'));
      await tester.pump();

      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(logins.items, isEmpty);
    });

    testWidgets('çöp boşken toplu işlemler kapalı', (tester) async {
      await pumpVault(tester);
      await openMenu(tester);
      await tester.tap(find.text('Çöp kutusu'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Diğer işlemler'), findsNothing);
    });
  });

  testWidgets('yazmak otomatik kilit süresini yeniliyor', (tester) async {
    await pumpVault(tester);
    await openAddPassword(tester);

    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(minutes: 4));
      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'n$i');
      await tester.pump();
    }
    expect(find.text('Tekrar hoş geldin'), findsNothing);

    await tester.pump(const Duration(minutes: 5, seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Tekrar hoş geldin'), findsOneWidget);
  });
  group('kart ve not', () {
    late FakeRecordRepository<CardContent> cardRepo;
    late FakeRecordRepository<NoteContent> noteRepo;
    late RecordingClipboard clipboard;

    setUp(() {
      clipboard = RecordingClipboard();
      cardRepo = FakeRecordRepository<CardContent>(
        items: [
          FakeRecordRepository.item(
            CardContent(
              name: 'Maaş kartı',
              number: '4111111111111111',
              expiry: CardExpiry(month: 12, year: 2099),
            ),
            id: 1,
          ),
          FakeRecordRepository.item(
            CardContent(
              name: 'Eski',
              number: '5555555555554444',
              expiry: CardExpiry(month: 1, year: 2020),
            ),
            id: 2,
          ),
        ],
      );
      noteRepo = FakeRecordRepository<NoteContent>(
        items: [
          FakeRecordRepository.item(
            NoteContent(name: 'Ev Wi-Fi', text: 'gizli-metin'),
            id: 3,
          ),
        ],
      );
    });

    Future<void> pumpMixed(WidgetTester tester) => pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      logins: logins,
      cards: cardRepo,
      notes: noteRepo,
      clipboard: clipboard,
    );

    testWidgets('parola formu kart ve not klasörlerini de öneriyor', (
      tester,
    ) async {
      cardRepo.items.add(
        FakeRecordRepository.item(
          CardContent(name: 'Yol', folder: 'Cüzdan'),
          id: 4,
        ),
      );
      noteRepo.items.add(
        FakeRecordRepository.item(
          NoteContent(name: 'Kod', text: 'x', folder: 'Ev'),
          id: 5,
        ),
      );
      await pumpMixed(tester);
      await openAddPassword(tester);
      await tapVisible(tester, find.text('Daha fazla seçenek'));
      await tapVisible(tester, find.widgetWithText(ActionChip, 'Klasör'));

      final suggestions = find.byKey(const Key('folder-suggestions'));
      for (final folder in ['Banka', 'Cüzdan', 'Ev']) {
        expect(
          find.descendant(of: suggestions, matching: find.text(folder)),
          findsOneWidget,
          reason: folder,
        );
      }
    });

    /// Alttaki menüden sekmeye geçer.
    Future<void> openCards(WidgetTester tester) =>
        openKasaList(tester, 'Kartlar');

    Future<void> openNotes(WidgetTester tester) =>
        openKasaList(tester, 'Notlar');

    testWidgets('üstte çip yok; Parolalar yalnızca parolaları gösterir', (
      tester,
    ) async {
      await pumpMixed(tester);

      expect(find.byType(FilterChip), findsNothing);
      expect(visibleNames(tester), ['İş Bankası', 'Posta', 'Zeka Oyunu']);
      expect(find.text('3 parolada ara'), findsOneWidget);
    });

    testWidgets('Kartlar sekmesi yalnızca kartları gösterir', (tester) async {
      await pumpMixed(tester);
      await openCards(tester);

      expect(visibleNames(tester), ['Eski', 'Maaş kartı']);
      expect(find.text('2 kartta ara'), findsOneWidget);
      // Parola klasörleri ve favorileri kart sekmesinde yok.
      expect(find.byType(FilterChip), findsNothing);
    });

    testWidgets('Notlar sekmesi yalnızca notları gösterir', (tester) async {
      await pumpMixed(tester);
      await openNotes(tester);

      expect(visibleNames(tester), ['Ev Wi-Fi']);
      expect(find.text('1 notta ara'), findsOneWidget);
    });

    testWidgets('sıralama üç sekmede aynı ayarı kullanır', (tester) async {
      await pumpMixed(tester);
      final byName = visibleNames(tester);
      await openMenu(tester);
      await tester.tap(find.text('Son değişene göre sırala'));
      await tester.pumpAndSettle();
      expect(visibleNames(tester), isNot(byName));

      await openCards(tester);
      await openMenu(tester);
      await tester.tap(find.text('Ada göre sırala'));
      await tester.pumpAndSettle();

      await openKasaList(tester, 'Parolalar');
      expect(visibleNames(tester), byName);
    });

    testWidgets("Kartlar'da klasörün son kartı çöpe gidince süzgeç kalkar", (
      tester,
    ) async {
      cardRepo.items.add(
        FakeRecordRepository.item(
          CardContent(name: 'Yol', folder: 'Cüzdan'),
          id: 4,
        ),
      );
      await pumpMixed(tester);
      await openCards(tester);
      await vaultMenuTap(tester, 'Klasör seç');
      await tester.tap(find.text('Cüzdan').last);
      await tester.pumpAndSettle();
      expect(visibleNames(tester), ['Yol']);

      await tester.tap(find.text('Yol'));
      await tester.pumpAndSettle();
      await openMenu(tester);
      await tester.tap(find.text('Çöp kutusuna taşı'));
      await tester.pumpAndSettle();

      expect(find.byType(CardDetailScreen), findsNothing);
      expect(find.byKey(VaultScreen.filterKey), findsNothing);
      expect(visibleNames(tester), ['Eski', 'Maaş kartı']);
    });

    testWidgets('parola raporu yalnızca Parolalar menüsünde', (tester) async {
      await pumpMixed(tester);
      await openMenu(tester);
      expect(find.text('Parola raporu'), findsOneWidget);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      await openCards(tester);
      await openMenu(tester);
      expect(find.text('Parola raporu'), findsNothing);
      expect(find.text('Çöp kutusu'), findsOneWidget);
      expect(find.text('Ada göre sırala'), findsOneWidget);
    });

    testWidgets('klasör seçenekleri sekmenin türünden', (tester) async {
      cardRepo.items.add(
        FakeRecordRepository.item(
          CardContent(name: 'Yol', folder: 'Cüzdan', favorite: true),
          id: 4,
        ),
      );
      await pumpMixed(tester);
      await vaultMenuTap(tester, 'Klasör seç');
      expect(find.text('Cüzdan'), findsNothing);
      await closeVaultMenu(tester);

      await openCards(tester);
      await openVaultMenu(tester);
      await tester.tap(find.text('Klasör seç').last);
      await tester.pumpAndSettle();
      expect(find.text('Cüzdan'), findsOneWidget);
      expect(find.text('Banka'), findsNothing);

      await tester.tap(find.text('Cüzdan'));
      await tester.pumpAndSettle();
      expect(visibleNames(tester), ['Yol']);
    });

    testWidgets('boş Kartlar ve Notlar sekmeleri ne yapılacağını söylüyor', (
      tester,
    ) async {
      cardRepo.items.clear();
      noteRepo.items.clear();
      await pumpMixed(tester);

      await openCards(tester);
      expect(find.textContaining('Henüz kart yok'), findsOneWidget);
      // İçe aktarma ve geri yükleme kısayolları yalnızca Parolalar'da.
      expect(find.text('Geri yükle'), findsNothing);

      await openNotes(tester);
      expect(find.textContaining('Henüz not yok'), findsOneWidget);
    });

    testWidgets('kart satırında son dört hane ve son kullanma görünür', (
      tester,
    ) async {
      await pumpMixed(tester);
      await openCards(tester);

      expect(find.text('Visa •••• 1111 · 12/99'), findsOneWidget);
      expect(find.text('Mastercard •••• 4444 · Süresi doldu'), findsOneWidget);
      expect(find.textContaining('4111111111111111'), findsNothing);
      expect(find.textContaining('4111 1111'), findsNothing);
    });

    testWidgets('kart satırındaki düğme numarayı kopyalar', (tester) async {
      await pumpMixed(tester);
      await openCards(tester);

      await tester.tap(find.byTooltip('Kart numarasını kopyala').first);
      await tester.pump();

      expect(
        clipboard.copied.single,
        anyOf('4111111111111111', '5555555555554444'),
      );
    });

    testWidgets('not satırında metin görünmez', (tester) async {
      await pumpMixed(tester);
      await openNotes(tester);

      expect(find.text('Ev Wi-Fi'), findsOneWidget);
      expect(find.textContaining('gizli-metin'), findsNothing);
    });

    testWidgets('satıra dokununca kart ve not ayrıntısı açılır', (
      tester,
    ) async {
      await pumpMixed(tester);
      await openCards(tester);

      await tester.tap(find.text('Maaş kartı'));
      await tester.pumpAndSettle();
      expect(find.byType(CardDetailScreen), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await openNotes(tester);
      await tester.tap(find.text('Ev Wi-Fi'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailScreen), findsOneWidget);
    });

    testWidgets('aramada kart sahibi değil numara aranmaz', (tester) async {
      await pumpMixed(tester);
      await openCards(tester);

      await search(tester, '4111');
      expect(visibleNames(tester), isEmpty);

      await search(tester, 'visa');
      expect(visibleNames(tester), ['Maaş kartı']);
    });

    testWidgets('"+" ile eklenen kart ve not kendi sekmesinde görünür', (
      tester,
    ) async {
      await pumpMixed(tester);

      await tester.tap(find.byKey(GlassNavBar.addKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kart'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Yol kartı');
      await tester.pump();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(visibleNames(tester), ['Eski', 'Maaş kartı', 'Yol kartı']);
      expect(find.byIcon(Icons.wallet_rounded), findsOneWidget);

      await tester.tap(find.byKey(GlassNavBar.addKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Güvenli not'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Kapı kodu');
      await tester.enterText(find.widgetWithText(TextField, 'Metin'), '1234');
      await tester.pump();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(visibleNames(tester), ['Ev Wi-Fi', 'Kapı kodu']);
      expect(find.byIcon(Icons.wallet_rounded), findsOneWidget);
    });

    testWidgets('kart çöp kutusu yalnızca kartları gösterir ve geri alır', (
      tester,
    ) async {
      cardRepo.items[0] = FakeRecordRepository.item(
        cardRepo.items[0].content.withTrashedAt(DateTime.utc(2026, 11, 5)),
        id: 1,
      );
      noteRepo.items[0] = FakeRecordRepository.item(
        noteRepo.items[0].content.withTrashedAt(DateTime.utc(2026, 11, 5)),
        id: 3,
      );
      logins.items[0] = FakeLoginRepository.item(
        logins.items[0].content.copyWith(trashedAt: DateTime.utc(2026, 11, 5)),
        id: 1,
      );
      await pumpMixed(tester);
      await openCards(tester);
      expect(visibleNames(tester), ['Eski']);

      await openMenu(tester);
      await tester.tap(find.text('Çöp kutusu'));
      await tester.pumpAndSettle();
      expect(find.text('Maaş kartı'), findsOneWidget);
      expect(find.text('Ev Wi-Fi'), findsNothing);
      expect(find.text('Posta'), findsNothing);

      await openMenu(tester);
      await tester.tap(find.text('Tümünü geri yükle'));
      await tester.pumpAndSettle();

      expect(find.text('Çöp kutusu boş.'), findsOneWidget);
      expect(cardRepo.items[0].content.isTrashed, isFalse);
      // Başka türün çöpüne dokunulmadı.
      expect(noteRepo.items[0].content.isTrashed, isTrue);
      expect(logins.items[0].content.isTrashed, isTrue);
    });

    testWidgets('not çöp kutusu yalnızca notları gösterir', (tester) async {
      noteRepo.items[0] = FakeRecordRepository.item(
        noteRepo.items[0].content.withTrashedAt(DateTime.utc(2026, 11, 5)),
        id: 3,
      );
      cardRepo.items[0] = FakeRecordRepository.item(
        cardRepo.items[0].content.withTrashedAt(DateTime.utc(2026, 11, 5)),
        id: 1,
      );
      await pumpMixed(tester);
      await openNotes(tester);
      await openMenu(tester);
      await tester.tap(find.text('Çöp kutusu'));
      await tester.pumpAndSettle();

      expect(find.text('Ev Wi-Fi'), findsOneWidget);
      expect(find.text('Maaş kartı'), findsNothing);
    });

    testWidgets('kalıcı silinen kart depodan çıkar', (tester) async {
      cardRepo.items[0] = FakeRecordRepository.item(
        cardRepo.items[0].content.withTrashedAt(DateTime.utc(2026, 11, 5)),
        id: 1,
      );
      await pumpMixed(tester);
      await openCards(tester);
      await openMenu(tester);
      await tester.tap(find.text('Çöp kutusu'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Kalıcı olarak sil'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Kalıcı olarak sil'));
      await tester.pumpAndSettle();

      expect(cardRepo.items, hasLength(1));
    });
  });
}

/// Liste ekranının ⋮ menüsünü açar.
Future<void> openVaultMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Diğer işlemler').first);
  await tester.pumpAndSettle();
}

/// Açık menüyü kapatır.
Future<void> closeVaultMenu(WidgetTester tester) async {
  await tester.tapAt(const Offset(4, 4));
  await tester.pumpAndSettle();
}

/// ⋮ menüsünden bir işi seçer.
Future<void> vaultMenuTap(WidgetTester tester, String label) async {
  await openVaultMenu(tester);
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}
