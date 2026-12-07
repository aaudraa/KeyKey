import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/desktop_settings.dart';
import 'package:keykey/core/platform/desktop_sync.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_desktop_api.dart';
import '../../support/fake_vault_service.dart';

/// Masaüstü ayarları C++'a uygulanır; bildirim alanının "Kilitle"si kasayı
/// kilitler (plan, Görev 7).
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;
  late FakeDesktopApi api;
  late DesktopBridge bridge;
  late ProviderContainer container;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() async {
    service = FakeVaultService(sodium);
    api = FakeDesktopApi();
    bridge = DesktopBridge(api, listen: false);
    container = ProviderContainer(
      overrides: [
        vaultServiceProvider.overrideWithValue(service),
        initialVaultStatusProvider.overrideWithValue(
          VaultOpen(service.newSession()),
        ),
        desktopBridgeProvider.overrideWithValue(bridge),
      ],
    );
    addTearDown(container.dispose);
    container.listen(desktopSyncProvider, (_, _) {});
    await container.read(desktopSettingsProvider.future);
    await pumpEventQueue();
  });

  Future<void> change(DesktopSettings Function(DesktopSettings) update) async {
    api.calls.clear();
    await container.read(desktopSettingsProvider.notifier).change(update);
    await pumpEventQueue();
  }

  test('açılışta ayarlar uygulanır', () {
    expect(api.calls, [
      'registerHotkey(6,76)',
      'setCloseToTray(true)',
      'setRunAtStartup(false)',
    ]);
    expect(container.read(desktopSyncProvider), isTrue);
  });

  test('kısayolla doldurma kapanınca kısayol bırakılır', () async {
    await change((s) => s.copyWith(quickFill: false));
    expect(api.calls, ['unregisterHotkey']);
    expect(container.read(desktopSyncProvider), isNull);
  });

  test('yalnızca değişen ayar uygulanır', () async {
    await change((s) => s.copyWith(runAtStartup: true));
    expect(api.calls, ['setRunAtStartup(true)']);
    await change((s) => s.copyWith(closeToTray: false));
    expect(api.calls, ['setCloseToTray(false)']);
  });

  test('kısayol kaydedilemezse durum false', () async {
    api.registerResult = false;
    await change(
      (s) => s.copyWith(
        hotkey: const Hotkey(
          modifiers: Hotkey.win | Hotkey.shift,
          virtualKey: 0x4B,
        ),
      ),
    );
    expect(api.calls, ['registerHotkey(12,75)']);
    expect(container.read(desktopSyncProvider), isFalse);
  });

  test('bildirim alanının "Kilitle"si kasayı kilitler', () async {
    bridge.onLockRequested();
    await pumpEventQueue();
    expect(container.read(vaultControllerProvider), isA<VaultLocked>());
  });
}
