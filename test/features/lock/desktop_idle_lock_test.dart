import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/desktop_settings.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/window_events.dart';
import 'package:keykey/features/lock/application/lock_clock.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';

import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_desktop_api.dart';
import '../../support/fake_vault_service.dart';

/// Windows'ta kasa bilgisayar kullanıldığı sürece açık kalır; bilgisayar
/// boşta kalınca kilitlenir. Tasarım: `resources/docs/
/// tarayici-eklentisi.md`, "Bilgisayarda kilit".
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
  late FakeDesktopApi api;
  late _FakeWindowEvents events;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    service = FakeVaultService(sodium);
    api = FakeDesktopApi();
    events = _FakeWindowEvents();
  });

  Future<void> pumpOpen(
    WidgetTester tester, {
    DesktopLock lock = DesktopLock.idle15,
  }) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(
          PlatformCapabilities.windows,
        ),
        windowEventsProvider.overrideWithValue(events),
        lockClockProvider.overrideWithValue(FakeLockClock()),
        desktopBridgeProvider.overrideWithValue(
          DesktopBridge(api, listen: false),
        ),
        desktopSettingsProvider.overrideWith(
          () => FixedDesktopSettings(
            const DesktopSettings().copyWith(lock: lock),
          ),
        ),
      ],
    );
    await tester.pumpAndSettle();
  }

  testWidgets('gizlenince kilitlenmiyor, bilgisayar kullanılıyorsa açık', (
    tester,
  ) async {
    await pumpOpen(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    // KeyKey penceresine 20 dakika dokunulmadı ama bilgisayar kullanılıyor.
    api.idle = const Duration(seconds: 3);
    await tester.pump(const Duration(minutes: 20));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(vaultText), findsOneWidget);
  });

  testWidgets('bilgisayar 15 dakika boşta kalınca kilitleniyor', (
    tester,
  ) async {
    await pumpOpen(tester);
    api.idle = const Duration(minutes: 14, seconds: 50);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text(vaultText), findsOneWidget);
    api.idle = const Duration(minutes: 15, seconds: 1);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsOneWidget);
  });

  testWidgets('5 dakikalık ayar', (tester) async {
    await pumpOpen(tester, lock: DesktopLock.idle5);
    api.idle = const Duration(minutes: 5, seconds: 1);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsOneWidget);
  });

  testWidgets('Win+L ve uyku yine hemen kilitliyor', (tester) async {
    await pumpOpen(tester);
    events.emit(WindowEvent.values.first);
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsOneWidget);
  });

  testWidgets('"KeyKey gizlenince" eski kurala döner: gizlenince hemen', (
    tester,
  ) async {
    await pumpOpen(tester, lock: DesktopLock.onHide);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(lockedTitle), findsOneWidget);
  });
}
