import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/vault/biometric_bridge.dart';
import 'package:keykey/features/lock/application/lock_notice.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/lock/presentation/lock_dial.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Kilit ekranının yeni düzeni (tasarım belgesi, "Kilit ekranı").
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() => service = FakeVaultService(sodium));

  Future<void> pumpLocked(WidgetTester tester) =>
      pumpKeyKey(tester, status: VaultLocked(service.header), service: service);

  LockDial dial(WidgetTester tester) =>
      tester.widget<LockDial>(find.byType(LockDial));

  testWidgets('kadran, hoş geldin, parola kutusu ve Kasayı aç', (tester) async {
    await pumpLocked(tester);
    expect(find.byType(LockDial), findsOneWidget);
    expect(find.text('Tekrar hoş geldin'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Kasayı aç'), findsOneWidget);
    expect(find.text('Parolamı unuttum'), findsOneWidget);
    // Kadran parola kutusunun üstünde.
    expect(
      tester.getRect(find.byType(LockDial)).bottom,
      lessThan(tester.getRect(find.byType(TextField)).top),
    );
  });

  // Senkronun istediği silme yapılamayınca kasa kilitli kalır; ekran nedenini
  // söyler ama silmeyi anmaz (ekranı bakan kasanın sahibi olmayabilir).
  testWidgets('senkron yüzünden kilitlenince nedeni yazıyor', (tester) async {
    await pumpLocked(tester);
    expect(find.text('Kasanı açmak için ana parolanı gir.'), findsOneWidget);

    ProviderScope.containerOf(tester.element(find.byType(LockDial)))
        .read(lockNoticeProvider.notifier)
        .show();
    await tester.pump();

    expect(
      find.text('Senkron bir işlemi bitiremediği için kasa kilitlendi.'),
      findsOneWidget,
    );
  });

  testWidgets('yazdıkça kadran döner, silince geri gelir', (tester) async {
    await pumpLocked(tester);
    expect(dial(tester).turns, 0);
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    expect(dial(tester).turns, 3);
    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump();
    expect(dial(tester).turns, 1);
  });

  testWidgets('yanlış parolada kadran reddeder; yazınca durulur', (
    tester,
  ) async {
    await pumpLocked(tester);
    await tester.enterText(find.byType(TextField), 'yanlış');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Kasayı aç'));
    await tester.pumpAndSettle();
    expect(dial(tester).state, LockDialState.rejected);
    expect(dial(tester).turns, 0);
    await tester.enterText(find.byType(TextField), 'y');
    await tester.pump();
    expect(dial(tester).state, LockDialState.idle);
  });

  testWidgets('doğru parolada kadran açılır', (tester) async {
    await pumpLocked(tester);
    service.unlockGate = Completer<void>();
    await tester.enterText(
      find.byType(TextField),
      FakeVaultService.correctPassword,
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Kasayı aç'));
    await tester.pump();
    expect(dial(tester).state, LockDialState.opening);
    service.unlockGate!.complete();
    await tester.pumpAndSettle();
  });

  // Proje sahibi (2026-12-13): parmak iziyle açılınca kadran dönmüyordu;
  // kasa kadran turunu bitirmeden açılıyordu.
  testWidgets('parmak iziyle açılınca kadran döner, kasa tur bitince açılır', (
    tester,
  ) async {
    service
      ..biometricSupportValue = BiometricSupport.available
      ..biometricEnabled = true
      ..nextBiometric = const BiometricSuccess(null)
      ..biometricGate = Completer<void>();
    await pumpKeyKey(
      tester,
      status: VaultLocked(service.header),
      service: service,
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.biometricPrompts, 1);
    expect(dial(tester).state, LockDialState.idle);

    service.biometricGate!.complete();
    await tester.pump();
    await tester.pump();
    expect(dial(tester).state, LockDialState.opening);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LockDial)),
    );
    expect(container.read(vaultControllerProvider), isA<VaultLocked>());

    await tester.pumpAndSettle();
    expect(container.read(vaultControllerProvider), isA<VaultOpen>());
  });

  testWidgets('parmak izi kapalıyken daire yok', (tester) async {
    await pumpLocked(tester);
    expect(find.byTooltip('Parmak izi kullan'), findsNothing);
  });

  testWidgets('parmak izi açıkken daire Kasayı aç yanında', (tester) async {
    service
      ..biometricSupportValue = BiometricSupport.available
      ..biometricEnabled = true
      ..nextBiometric = const BiometricCancelled();
    await pumpLocked(tester);
    final finger = find.byTooltip('Parmak izi kullan');
    expect(finger, findsOneWidget);
    final open = find.widgetWithText(FilledButton, 'Kasayı aç');
    expect(
      tester.getCenter(finger).dy,
      moreOrLessEquals(tester.getCenter(open).dy, epsilon: 1),
    );
    expect(tester.getCenter(finger).dx, lessThan(tester.getCenter(open).dx));
  });

  // Proje sahibi (2026-12-04): doldurmada parmak izi penceresinden önce
  // klavye anlık açılıp kapanıyor, ekranın yarısı kararıyordu.
  bool focused(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

  testWidgets('parmak izi kapalıyken kutu odakta, klavye açık', (tester) async {
    await pumpLocked(tester);
    expect(focused(tester), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('parmak izi isteği sürerken klavye açılmaz; iptalde açılır', (
    tester,
  ) async {
    service
      ..biometricSupportValue = BiometricSupport.available
      ..biometricEnabled = true
      ..nextBiometric = const BiometricCancelled()
      ..biometricGate = Completer<void>();
    await pumpKeyKey(
      tester,
      status: VaultLocked(service.header),
      service: service,
      settle: false,
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(service.biometricPrompts, 1);
    expect(focused(tester), isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    service.biometricGate!.complete();
    await tester.pumpAndSettle();
    expect(focused(tester), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  for (final outcome in <BiometricOutcome<void>>[
    const BiometricFailed(),
    const BiometricLockedOut(),
    const BiometricInvalidated(),
  ]) {
    testWidgets('parmak izi ${outcome.runtimeType} olunca kutu odaklanır', (
      tester,
    ) async {
      service
        ..biometricSupportValue = BiometricSupport.available
        ..biometricEnabled = true
        ..nextBiometric = outcome;
      await pumpLocked(tester);
      expect(focused(tester), isTrue);
    });
  }

  for (final size in [const Size(320, 568), const Size(360, 640)]) {
    testWidgets('${size.width.toInt()}×${size.height.toInt()} klavye '
        'açıkken taşma yok, kadran küçülür, açıklama gizli', (tester) async {
      tester.view
        ..physicalSize = size * 3
        ..devicePixelRatio = 3
        ..viewInsets = const FakeViewPadding(bottom: 280 * 3);
      addTearDown(tester.view.reset);
      await pumpLocked(tester);
      expect(tester.takeException(), isNull);
      final dialSize = tester.getSize(find.byType(LockDial)).width;
      expect(dialSize, lessThan(248));
      expect(dialSize, greaterThanOrEqualTo(120));
      expect(find.text('Kasanı açmak için ana parolanı gir.'), findsNothing);
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
    });
  }

  testWidgets('geniş pencerede en çok 420 genişliğinde, ortada', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpLocked(tester);
    final field = tester.getRect(find.byType(TextField));
    expect(field.width, lessThanOrEqualTo(420));
    expect(field.center.dx, moreOrLessEquals(600, epsilon: 1));
  });
}
