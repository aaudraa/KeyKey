import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/app.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/features/home/presentation/home_screen.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/presentation/kasa_screen.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';

void main() {
  group('resumeLocationFor', () {
    const id = '0a1b2c3d';
    for (final (path, want) in [
      // Kayıt adresleri olduğu gibi.
      (AppRoutes.vaultItem(id), AppRoutes.vaultItem(id)),
      (AppRoutes.cardItem(id), AppRoutes.cardItem(id)),
      (AppRoutes.noteItem(id), AppRoutes.noteItem(id)),
      (AppRoutes.homeLogin(id), AppRoutes.homeLogin(id)),
      (AppRoutes.homeCard(id), AppRoutes.homeCard(id)),
      (AppRoutes.homeNote(id), AppRoutes.homeNote(id)),
      // Listeler ve altları kendi listesinin köküne.
      (AppRoutes.vault, AppRoutes.vault),
      (AppRoutes.logins, AppRoutes.logins),
      (AppRoutes.vaultNew, AppRoutes.logins),
      (AppRoutes.vaultTrash, AppRoutes.logins),
      (AppRoutes.vaultReport, AppRoutes.logins),
      (AppRoutes.vaultItemEdit(id), AppRoutes.logins),
      (AppRoutes.favorites, AppRoutes.favorites),
      ('/kasa/klasor', AppRoutes.vault),
      (AppRoutes.cards, AppRoutes.cards),
      (AppRoutes.cardNew, AppRoutes.cards),
      (AppRoutes.cardItemEdit(id), AppRoutes.cards),
      (AppRoutes.notesTrash, AppRoutes.notes),
      (AppRoutes.authenticatorNew, AppRoutes.authenticator),
      (AppRoutes.sync, AppRoutes.settings),
      (AppRoutes.home, AppRoutes.home),
      // Eski ya da bilinmeyen adres ana sayfaya.
      ('/kasa/eski', AppRoutes.home),
      ('/xyz', AppRoutes.home),
      ('/', AppRoutes.home),
    ]) {
      test('$path → $want', () => expect(resumeLocationFor(path), want));
    }
  });

  test('klasör adresi adı sorguda taşır', () {
    expect(AppRoutes.folder('İş & Ev'), startsWith('/kasa/klasor?ad='));
    expect(
      Uri.parse(AppRoutes.folder('İş & Ev')).queryParameters['ad'],
      'İş & Ev',
    );
  });

  group('telefonda', () {
    late SodiumSumo sodium;
    setUpAll(() async => sodium = await SodiumSumoInit.init());

    Future<void> pump(WidgetTester tester, {String? location}) async {
      final service = FakeVaultService(sodium);
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        location: location ?? AppRoutes.home,
        logins: FakeLoginRepository(
          items: [
            FakeLoginRepository.item(
              const LoginContent(name: 'Posta', password: 'p'),
              id: 1,
            ),
          ],
        ),
      );
    }

    String where(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(KeyKeyApp)))
            .read(routerProvider)
            .state
            .uri
            .path;

    testWidgets('açılışta ana sayfa; menüde dört sekme ve ortada "+"', (
      tester,
    ) async {
      await pump(tester);
      expect(where(tester), AppRoutes.home);
      expect(find.byType(HomeScreen), findsOneWidget);
      final xs = [
        tester.getCenter(find.byIcon(Icons.home_rounded)).dx,
        tester.getCenter(find.byIcon(Icons.wallet_outlined)).dx,
        tester.getCenter(find.byKey(GlassNavBar.addKey)).dx,
        tester.getCenter(find.byIcon(Icons.shield_outlined)).dx,
        tester.getCenter(find.byIcon(Icons.settings_outlined)).dx,
      ];
      expect(xs, [...xs]..sort());
    });

    testWidgets('Kasa → Parolalar → kayıt; ayrıntıda menü yok, geri sırayla', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.byIcon(Icons.wallet_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(KasaScreen), findsOneWidget);

      await tester.tap(find.text('Parolalar'));
      await tester.pumpAndSettle();
      expect(where(tester), AppRoutes.logins);
      await tester.tap(find.text('Posta'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginDetailScreen), findsOneWidget);
      // Ayrıntı menünün üstünü örter.
      expect(find.byKey(GlassNavBar.pillKey).hitTestable(), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(where(tester), AppRoutes.logins);
      expect(find.byType(VaultScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(where(tester), AppRoutes.vault);
    });

    testWidgets("etkin Kasa sekmesine dokunmak listeden Kasa'ya döner", (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.logins);
      expect(find.byType(VaultScreen), findsOneWidget);
      await tester.tap(find.byIcon(Icons.wallet_rounded));
      await tester.pumpAndSettle();
      expect(where(tester), AppRoutes.vault);
    });

    testWidgets('ana sayfadan açılan ayrıntıdan geri ana sayfaya', (
      tester,
    ) async {
      await pump(tester);
      final router = ProviderScope.containerOf(
        tester.element(find.byType(KeyKeyApp)),
      ).read(routerProvider);
      unawaited(
        router.push(AppRoutes.homeLogin('00000000000000000000000000000001')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LoginDetailScreen), findsOneWidget);
      expect(find.byKey(GlassNavBar.pillKey).hitTestable(), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(where(tester), AppRoutes.home);
    });
  });
}
