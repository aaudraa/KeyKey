import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/app.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/features/home/presentation/home_screen.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/presentation/kasa_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';
import '../support/kasa_nav.dart';

void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    service = FakeVaultService(sodium);
  });

  Future<void> pumpApp(WidgetTester tester, {Locale? locale}) => pumpKeyKey(
    tester,
    status: VaultOpen(service.newSession()),
    service: service,
    locale: locale ?? const Locale('tr'),
  );

  testWidgets('kasa açıkken uygulama kasa ekranıyla açılıyor', (tester) async {
    await pumpApp(tester, locale: const Locale('tr'));

    expect(
      find.text('Henüz parola yok. Eklemek için alttaki + düğmesine dokun.'),
      findsOneWidget,
    );
  });

  testWidgets('kilitlenince açık bildirim kapanır', (tester) async {
    await pumpApp(tester, locale: const Locale('tr'));
    final context = tester.element(find.byType(KeyKeyApp));
    showKkSnack(tester.element(find.text('Parolalar').first), 'Çöpe taşındı');
    await tester.pumpAndSettle();
    expect(find.byType(KkSnack), findsOneWidget);

    ProviderScope.containerOf(context)
        .read(vaultControllerProvider.notifier)
        .lock();
    await tester.pumpAndSettle();
    expect(find.byType(KkSnack), findsNothing);
  });

  // Telefon denemesinde değil, uçtan uca testte görüldü (2026-12-05): +
  // ile kaydedilen notun listesinde Kasa sekmesine dokunmak Kasa'ya
  // dönmüyordu; listenin altında Kasa ekranı yoktu.
  for (final location in [AppRoutes.notes, AppRoutes.cards, AppRoutes.logins]) {
    testWidgets('$location altında Kasa yokken Kasa sekmesi Kasaya döner', (
      tester,
    ) async {
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        location: location,
      );
      expect(find.byType(KasaScreen), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byType(GlassNavBar),
          matching: find.byIcon(Icons.wallet_rounded),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(KasaScreen).hitTestable(), findsOneWidget);
    });
  }

  testWidgets('alt menüden ekranlar arasında geçiliyor', (tester) async {
    await pumpApp(tester, locale: const Locale('tr'));

    await tester.tap(find.byIcon(Icons.shield_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Henüz 2FA hesabı yok'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Ana parolayı değiştir'), findsOneWidget);

    await openKasaList(tester, 'Kartlar');
    expect(find.textContaining('Henüz kart yok'), findsOneWidget);

    await openKasaList(tester, 'Notlar');
    expect(find.textContaining('Henüz not yok'), findsOneWidget);

    await openKasaList(tester, 'Parolalar');
    expect(find.textContaining('Henüz parola yok'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  group('tema sistem ayarını izliyor', () {
    Brightness currentBrightness(WidgetTester tester) {
      final context = tester.element(find.byType(Scaffold).first);
      return Theme.of(context).brightness;
    }

    testWidgets('açık tema', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await pumpApp(tester);

      expect(currentBrightness(tester), Brightness.light);
    });

    testWidgets('koyu tema', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await pumpApp(tester);

      expect(currentBrightness(tester), Brightness.dark);
    });
  });

  group('dil cihaz diline göre seçiliyor', () {
    testWidgets('Türkçe', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, locale: const Locale('tr', 'TR'));

      // Sekme adı görünmez; ekran okuyucu etiketi dili gösterir.
      expect(find.bySemanticsLabel(RegExp(r'^Kasa\n')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('İngilizce', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, locale: const Locale('en', 'US'));

      // Sekme adı görünmez; ekran okuyucu etiketi dili gösterir.
      expect(find.bySemanticsLabel(RegExp(r'^Vault\n')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('desteklenmeyen dilde İngilizceye düşüyor', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, locale: const Locale('de', 'DE'));

      // Sekme adı görünmez; ekran okuyucu etiketi dili gösterir.
      expect(find.bySemanticsLabel(RegExp(r'^Vault\n')), findsOneWidget);
      semantics.dispose();
    });
  });
}
