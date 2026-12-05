import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/add_panel.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:keykey/features/vault/presentation/card_edit_screen.dart';
import 'package:keykey/features/vault/presentation/login_edit_screen.dart';
import 'package:keykey/features/vault/presentation/note_edit_screen.dart';
import 'package:keykey/features/vault/presentation/trash_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';

/// Kayıtları hiç yüklenmeyen depo: kasa "yükleniyor"da kalır.
class _SlowLogins extends FakeLoginRepository {
  final _never = Completer<LoadedLogins>();

  @override
  Future<LoadedLogins> loadAll() => _never.future;
}

/// Anlam ağacında şu an bulunan bütün etiketler ve ipuçları.
List<String> _labels(WidgetTester tester) {
  final labels = <String>[];
  bool visit(SemanticsNode node) {
    if (node.label.isNotEmpty) labels.add(node.label);
    if (node.tooltip.isNotEmpty) labels.add(node.tooltip);
    node.visitChildren(visit);
    return true;
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return labels;
}

String _location(WidgetTester tester) {
  final context = tester.element(find.byType(Navigator).first);
  return GoRouter.of(context).routerDelegate.currentConfiguration.uri.path;
}

void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    service = FakeVaultService(sodium);
  });

  Future<void> pumpApp(WidgetTester tester) => pumpKeyKey(
    tester,
    status: VaultOpen(service.newSession()),
    service: service,
  );

  Future<void> openPanel(WidgetTester tester) async {
    await tester.tap(find.byKey(GlassNavBar.addKey));
    await tester.pumpAndSettle();
  }

  Future<void> goTab(WidgetTester tester, IconData icon) async {
    await tester.tap(
      find.descendant(
        of: find.byType(GlassNavBar),
        matching: find.byIcon(icon),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (name, icon) in [
    ('Parolalar', null),
    ('2FA', Icons.shield_outlined),
    ('Ayarlar', Icons.settings_outlined),
  ]) {
    testWidgets('$name sekmesinde "+" türü sorar, Parola formu açar', (
      tester,
    ) async {
      await pumpApp(tester);
      if (icon != null) await goTab(tester, icon);
      final handle = tester.ensureSemantics();
      await openPanel(tester);
      expect(find.text('Parola'), findsOneWidget);
      expect(find.text('2FA kodu'), findsOneWidget);
      // Kapat düğmesi pencerenin üstünde; menü panelin altında kalır.
      expect(
        find.descendant(
          of: find.byKey(AddPanel.boxKey),
          matching: find.byTooltip('Kapat'),
        ),
        findsOneWidget,
      );
      handle.dispose();

      await tester.tap(find.text('Parola'));
      await tester.pumpAndSettle();
      expect(_location(tester), AppRoutes.vaultNew);
      expect(find.byType(LoginEditScreen), findsOneWidget);
      expect(find.byType(GlassNavBar), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      // Kaydetmeden çıkılınca parola listesine dönülür (Kasa sekmesi).
      expect(_location(tester), AppRoutes.logins);
      expect(find.byType(GlassNavBar), findsOneWidget);
      expect(find.byIcon(Icons.wallet_rounded), findsOneWidget);
    });
  }

  for (final (name, inset) in [
    ('düğmeli gezinme', 48.0),
    ('hareketli gezinme', 24.0),
  ]) {
    testWidgets('$name: kutu kenarlardan 8 içeride, menüyü örter', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(400, 800) * tester.view.devicePixelRatio
        ..padding = FakeViewPadding(
          bottom: inset * tester.view.devicePixelRatio,
        );
      addTearDown(tester.view.reset);
      await pumpApp(tester);
      await openPanel(tester);

      final screen = tester.getSize(find.byType(AddPanel));
      final box = tester.getRect(find.byKey(AddPanel.boxKey));
      final pill = tester.getRect(find.byKey(GlassNavBar.pillKey));
      expect(box.left, moreOrLessEquals(8, epsilon: 0.5));
      expect(screen.width - box.right, moreOrLessEquals(8, epsilon: 0.5));
      expect(
        screen.height - box.bottom,
        moreOrLessEquals(8 + inset, epsilon: 0.5),
      );
      expect(box.top, lessThan(pill.top));
      expect(box.bottom, greaterThan(pill.bottom));
    });
  }

  testWidgets('yatay ekranda ve büyük yazıda kutu ekrana sığıyor', (
    tester,
  ) async {
    // Yön kilitli değil; yatay telefonda yükseklik ~360 dp.
    tester.view
      ..physicalSize = const Size(720, 360)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester);
    await openPanel(tester);

    final box = tester.getRect(find.byKey(AddPanel.boxKey));
    expect(box.top, greaterThanOrEqualTo(0));
    // Üstteki satıra kaydırıp dokunulabiliyor.
    await tester.ensureVisible(find.text('Parola'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parola'));
    await tester.pumpAndSettle();
    expect(_location(tester), AppRoutes.vaultNew);
  });

  testWidgets('"+" kutusu alt menünün parçası: cam kalır', (tester) async {
    await pumpApp(tester);
    await openPanel(tester);
    expect(
      find.descendant(
        of: find.byKey(AddPanel.boxKey),
        matching: find.byType(BackdropFilter),
      ),
      findsOneWidget,
    );
  });

  // Telefonda görüldü (2026-12-04): ana sayfadan + ile açılan formda
  // klavye açılmıyordu, Ad alanı odaklanmıyordu.
  for (final (box, screen) in [
    ('Parola', LoginEditScreen),
    ('Kart', CardEditScreen),
    ('Not', NoteEditScreen),
  ]) {
    testWidgets('ana sayfadan + ile açılan $box formunda Ad odakta', (
      tester,
    ) async {
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        location: AppRoutes.home,
      );
      await openPanel(tester);
      await tester.tap(
        find.descendant(
          of: find.byKey(AddPanel.boxKey),
          matching: find.text(box),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      final focused = FocusManager.instance.primaryFocus?.context;
      expect(focused, isNotNull);
      final field = focused!.findAncestorWidgetOfExactType<TextField>();
      expect(field?.decoration?.labelText, 'Ad');
    });
  }

  testWidgets('2×2 kutu: Parola, 2FA kodu, Kart, Not; altta üretici', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPanel(tester);
    Finder inBox(String text) => find.descendant(
      of: find.byKey(AddPanel.boxKey),
      matching: find.text(text),
    );
    for (final text in ['Parola', '2FA kodu', 'Kart', 'Not']) {
      expect(inBox(text), findsOneWidget, reason: text);
    }
    expect(find.text('Ne eklemek istiyorsun?'), findsOneWidget);
    // Başlıkların sol üst köşeleri: kutular üstten hizalı.
    final password = tester.getTopLeft(inBox('Parola'));
    final otp = tester.getTopLeft(inBox('2FA kodu'));
    final card = tester.getTopLeft(inBox('Kart'));
    final note = tester.getTopLeft(inBox('Not'));
    expect(otp.dy, moreOrLessEquals(password.dy, epsilon: 1));
    expect(otp.dx, greaterThan(password.dx));
    expect(card.dy, greaterThan(password.dy));
    expect(note.dy, moreOrLessEquals(card.dy, epsilon: 1));
    expect(note.dx, greaterThan(card.dx));
    Size tile(AddChoice choice) =>
        tester.getSize(find.byKey(AddPanel.tileKey(choice)));
    expect(tile(AddChoice.password).height, greaterThanOrEqualTo(116));
    expect(tile(AddChoice.otpManual).height, tile(AddChoice.password).height);
    expect(tile(AddChoice.note).height, tile(AddChoice.card).height);
    final generator = tester.getRect(inBox('Güçlü parola üret'));
    expect(generator.top, greaterThan(card.dy));
  });

  // Emülatörde görüldü (2026-12-05): üretici simgesi koyu zeminde
  // kayboluyordu, kutucuklar zeminden ayrılmıyordu.
  for (final dark in [false, true]) {
    testWidgets('kutucuklar ve üretici simgesi görünür (koyu: $dark)', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(tester);
      await openPanel(tester);
      final box = find.byKey(AddPanel.boxKey);
      final context = tester.element(box);
      final ink = Theme.of(context).colorScheme.onSurface;
      final icon = find.descendant(
        of: box,
        matching: find.byIcon(Icons.auto_awesome_rounded),
      );
      final shown = IconTheme.of(tester.element(icon)).color;
      expect(tester.widget<Icon>(icon).color ?? shown, ink);
      final tile = tester.widget<Material>(
        find
            .descendant(
              of: find.byKey(AddPanel.tileKey(AddChoice.password)),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(tile.color, KkGlass.of(context).surface2);
    });
  }

  testWidgets('"Güçlü parola üret" üreticiyi açar, parola kopyalanır', (
    tester,
  ) async {
    final clipboard = RecordingClipboard();
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      clipboard: clipboard,
    );
    await openPanel(tester);
    await tester.ensureVisible(find.text('Güçlü parola üret'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Güçlü parola üret'));
    await tester.pumpAndSettle();
    expect(find.byType(AddPanel), findsNothing);
    expect(find.text('Bunu kullan'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Kopyala'));
    await tester.pumpAndSettle();
    expect(clipboard.copied, hasLength(1));
    expect(clipboard.copied.single.length, greaterThanOrEqualTo(12));
    expect(find.widgetWithText(FilledButton, 'Kopyala'), findsNothing);
    expect(_location(tester), AppRoutes.logins);
  });

  testWidgets('"2FA kodu" dört yolu gösterir, geri oku döner', (tester) async {
    await pumpApp(tester);
    await openPanel(tester);
    await tester.tap(find.text('2FA kodu'));
    await tester.pumpAndSettle();
    expect(find.text('QR kodu tara'), findsOneWidget);
    expect(find.text('Görseldeki QR kodunu oku'), findsOneWidget);
    expect(find.text('Anahtarı elle gir'), findsOneWidget);
    expect(find.text('Başka uygulamadan aktar'), findsOneWidget);
    expect(find.text('Parola'), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byKey(AddPanel.boxKey),
        matching: find.byTooltip('Geri'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Parola'), findsOneWidget);
    expect(find.text('QR kodu tara'), findsNothing);
  });

  testWidgets('kamerası olmayan platformda "QR kodu tara" yok', (tester) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(
          PlatformCapabilities.windows,
        ),
      ],
    );
    await openPanel(tester);
    await tester.tap(find.text('2FA kodu'));
    await tester.pumpAndSettle();
    expect(find.text('QR kodu tara'), findsNothing);
    expect(find.text('Görseldeki QR kodunu oku'), findsOneWidget);
    expect(find.text('Anahtarı elle gir'), findsOneWidget);
  });

  testWidgets('"Anahtarı elle gir" 2FA formunu, "QR kodu tara" taramayı açar', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPanel(tester);
    await tester.tap(find.text('2FA kodu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anahtarı elle gir'));
    await tester.pumpAndSettle();
    expect(_location(tester), AppRoutes.authenticatorNew);
    expect(find.byType(GlassNavBar), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_location(tester), AppRoutes.authenticator);

    await openPanel(tester);
    await tester.tap(find.text('2FA kodu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QR kodu tara'));
    await tester.pumpAndSettle();
    expect(_location(tester), AppRoutes.authenticatorScan);
    expect(find.byType(GlassNavBar), findsOneWidget);
  });

  testWidgets('karartma, "Kapat" ve geri tuşu kutuyu kapatır', (tester) async {
    await pumpApp(tester);

    await openPanel(tester);
    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();
    expect(find.byType(AddPanel), findsNothing);

    await openPanel(tester);
    await tester.tap(
      find.descendant(
        of: find.byKey(AddPanel.boxKey),
        matching: find.byTooltip('Kapat'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AddPanel), findsNothing);

    await openPanel(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AddPanel), findsNothing);
    expect(_location(tester), AppRoutes.logins);
  });

  testWidgets('ayrıntı açıkken geri tuşu önce kutuyu kapatır', (tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byType(Navigator).first);
    unawaited(GoRouter.of(context).push(AppRoutes.vaultTrash));
    await tester.pumpAndSettle();
    expect(find.text('Çöp kutusu'), findsWidgets);
    expect(find.byType(TrashScreen), findsOneWidget);

    await openPanel(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AddPanel), findsNothing);
    expect(find.byType(TrashScreen), findsOneWidget);
  });

  testWidgets('"Parola"ya art arda iki dokunuş tek form açar', (tester) async {
    await pumpApp(tester);
    await openPanel(tester);
    await tester.tap(find.text('Parola'));
    await tester.tap(find.text('Parola'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(LoginEditScreen), findsOneWidget);
  });

  testWidgets('kutu açıkken kasa kilitlenirse açılınca kutu kapalı', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPanel(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GlassNavBar)),
    );
    container.read(vaultControllerProvider.notifier).lock();
    await tester.pumpAndSettle();
    expect(find.byType(AddPanel), findsNothing);
    await container
        .read(vaultControllerProvider.notifier)
        .unlockWithPassword(FakeVaultService.correctPassword);
    await tester.pumpAndSettle();
    expect(find.byType(GlassNavBar), findsOneWidget);
    expect(find.byType(AddPanel), findsNothing);
  });

  testWidgets('kutu açıkken liste ekran okuyucudan gizlenir', (tester) async {
    await pumpApp(tester);
    final handle = tester.ensureSemantics();
    expect(_labels(tester).any((l) => l.contains('Henüz parola yok')), isTrue);
    await openPanel(tester);
    final labels = _labels(tester);
    expect(labels.any((l) => l.contains('Henüz parola yok')), isFalse);
    expect(labels.any((l) => l.startsWith('Parolalar\n')), isFalse);
    expect(labels.any((l) => l.contains('Parola')), isTrue);
    expect(labels, contains('Kapat'));
    handle.dispose();
  });

  testWidgets('animasyonlar kapalıyken kutu tek karede açılır', (tester) async {
    await pumpApp(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    await tester.tap(find.byKey(GlassNavBar.addKey));
    await tester.pump();
    await tester.pump();
    expect(find.text('Parola'), findsOneWidget);
    final fades = tester.widgetList<FadeTransition>(
      find.descendant(
        of: find.byType(AddPanel),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fades, isNotEmpty);
    for (final fade in fades) {
      expect(fade.opacity.value, 1);
    }
  });

  testWidgets('"Kart" kart formunu açar', (tester) async {
    await pumpApp(tester);
    await openPanel(tester);

    await tester.tap(find.text('Kart'));
    await tester.pumpAndSettle();

    expect(_location(tester), AppRoutes.cardNew);
    expect(find.byType(CardEditScreen), findsOneWidget);
  });

  testWidgets('"Güvenli not" not formunu açar', (tester) async {
    await pumpApp(tester);
    await openPanel(tester);

    await tester.tap(find.text('Güvenli not'));
    await tester.pumpAndSettle();

    expect(_location(tester), AppRoutes.noteNew);
    expect(find.byType(NoteEditScreen), findsOneWidget);
  });

  testWidgets('kayıtlar yüklenmeden "Kart" etkisiz', (tester) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      logins: _SlowLogins(),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(GlassNavBar.addKey));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Kart'), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CardEditScreen), findsNothing);
  });

  testWidgets('kayıtlar yüklenmeden "Parola" etkisiz', (tester) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      logins: _SlowLogins(),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(GlassNavBar.addKey));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Parola'), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LoginEditScreen), findsNothing);
  });

  testWidgets('menü form ekranlarında gizli, diğer ekranlarda görünür', (
    tester,
  ) async {
    await pumpApp(tester);
    final router = GoRouter.of(tester.element(find.byType(Navigator).first));
    for (final (path, visible) in [
      (AppRoutes.vaultNew, false),
      (AppRoutes.vaultItem('00'), false),
      (AppRoutes.authenticatorNew, false),
      (AppRoutes.changePassword, false),
      (AppRoutes.vaultReport, true),
      (AppRoutes.vaultTrash, true),
      (AppRoutes.authenticatorScan, true),
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(
        find.byType(GlassNavBar),
        visible ? findsOneWidget : findsNothing,
        reason: path,
      );
      router.go(AppRoutes.logins);
      await tester.pumpAndSettle();
    }
  });
}
