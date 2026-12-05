import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/window_events.dart';
import 'package:keykey/features/lock/application/lock_clock.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Windows'ta oturum kilidi, ekranın kapanması ve uyku kasayı her ayarda
/// hemen kilitler; odak kaybı kilitlemez; küçültme ayara uyar. Tasarım:
/// `resources/docs/windows.md`, "Kilit".
final class _FakeWindowEvents implements WindowEvents {
  final _controller = StreamController<WindowEvent>.broadcast();

  @override
  Stream<WindowEvent> get events => _controller.stream;

  void emit(WindowEvent event) => _controller.add(event);
}

void main() {
  const lockedTitle = 'Tekrar hoş geldin';
  const vaultText = 'Henüz parola yok. Eklemek için alttaki + düğmesine dokun.';

  late SodiumSumo sodium;
  late FakeVaultService service;
  late _FakeWindowEvents events;
  late FakeLockClock clock;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    service = FakeVaultService(sodium);
    events = _FakeWindowEvents();
    clock = FakeLockClock();
  });

  void setLifecycle(WidgetTester tester, AppLifecycleState target) {
    const order = [
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    var index = order.indexOf(
      tester.binding.lifecycleState ?? AppLifecycleState.resumed,
    );
    final end = order.indexOf(target);
    while (index != end) {
      index += index < end ? 1 : -1;
      tester.binding.handleAppLifecycleStateChanged(order[index]);
    }
  }

  Future<void> pumpOpen(
    WidgetTester tester, {
    PlatformCapabilities capabilities = PlatformCapabilities.windows,
  }) => pumpKeyKey(
    tester,
    status: VaultOpen(service.newSession()),
    service: service,
    settings: FakeSettingsRepository(
      AppSettings.defaults.copyWith(backgroundLock: BackgroundLock.minute1),
    ),
    extraOverrides: [
      platformCapabilitiesProvider.overrideWithValue(capabilities),
      windowEventsProvider.overrideWithValue(events),
      lockClockProvider.overrideWithValue(clock),
    ],
  );

  for (final event in WindowEvent.values) {
    testWidgets('$event 1 dakikalık ayarda da hemen kilitliyor', (
      tester,
    ) async {
      await pumpOpen(tester);
      expect(find.text(vaultText), findsOneWidget);
      events.emit(event);
      await tester.pumpAndSettle();
      expect(find.text(lockedTitle), findsOneWidget);
    });
  }

  testWidgets('odak kaybı (inactive) kilitlemiyor', (tester) async {
    await pumpOpen(tester);
    setLifecycle(tester, AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 70));
    setLifecycle(tester, AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(vaultText), findsOneWidget);
  });

  testWidgets('küçültme (hidden) 1 dakikalık ayara uyuyor', (tester) async {
    await pumpOpen(tester);
    setLifecycle(tester, AppLifecycleState.hidden);
    clock.advance(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 30));
    expect(find.text(lockedTitle), findsNothing);
    clock.advance(const Duration(seconds: 31));
    await tester.pump(const Duration(seconds: 31));
    setLifecycle(tester, AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsOneWidget);
  });

  testWidgets('fare hareketi ve tekerlek dokunmama süresini yeniliyor', (
    tester,
  ) async {
    await pumpOpen(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(100, 100));
    addTearDown(mouse.removePointer);
    for (var minute = 0; minute < 3; minute++) {
      await tester.pump(const Duration(minutes: 4));
      await mouse.moveTo(Offset(100, 120.0 + minute));
      await tester.pump();
    }
    await tester.pump(const Duration(minutes: 4));
    tester.binding.handlePointerEvent(
      const PointerScrollEvent(
        position: Offset(100, 100),
        scrollDelta: Offset(0, 20),
      ),
    );
    await tester.pump(const Duration(minutes: 4));
    expect(find.text(lockedTitle), findsNothing);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsOneWidget);
  });

  testWidgets("Android'de klavye tuşu ve fare süreyi yenilemiyor", (
    tester,
  ) async {
    // Android'in davranışı Windows'la değişmedi: yalnızca dokunma ve yazma.
    await pumpOpen(tester, capabilities: PlatformCapabilities.android);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(100, 100));
    addTearDown(mouse.removePointer);
    await tester.pump(const Duration(minutes: 4));
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    await mouse.moveTo(const Offset(100, 140));
    await tester.pump(const Duration(minutes: 1, seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsOneWidget);
  });

  testWidgets('klavye tuşu dokunmama süresini yeniliyor', (tester) async {
    await pumpOpen(tester);
    await tester.pump(const Duration(minutes: 4));
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump(const Duration(minutes: 4));
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsNothing);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsOneWidget);
  });
}
