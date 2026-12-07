import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/desktop_settings.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';

/// Masaüstü ayarlarını C++'a uygular (açılışta ve her değişiklikte yalnızca
/// değişeni) ve bildirim alanının "Kilitle"sini kasaya bağlar. Durum,
/// kısayolun kaydedilip kaydedilemediği: kısayolla doldurma kapalıysa ya
/// da henüz uygulanmadıysa `null`. Uygulama Windows'ta bunu açık tutar
/// (`app.dart`).
final desktopSyncProvider = NotifierProvider<DesktopSync, bool?>(
  DesktopSync.new,
);

final class DesktopSync extends Notifier<bool?> {
  DesktopSettings? _applied;

  @override
  bool? build() {
    final bridge = ref.watch(desktopBridgeProvider);
    if (bridge == null) return null;
    final lock = bridge.lockRequested.listen(
      (_) => ref.read(vaultControllerProvider.notifier).lock(),
    );
    ref
      ..onDispose(lock.cancel)
      ..listen(desktopSettingsProvider, (_, next) {
        final settings = next.value;
        if (settings != null) unawaited(_apply(bridge, settings));
      }, fireImmediately: true);
    return null;
  }

  Future<void> _apply(DesktopBridge bridge, DesktopSettings next) async {
    final previous = _applied;
    _applied = next;
    final api = bridge.api;
    if (previous == null ||
        previous.quickFill != next.quickFill ||
        previous.hotkey != next.hotkey) {
      if (next.quickFill) {
        state = await api.registerHotkey(
          next.hotkey.modifiers,
          next.hotkey.virtualKey,
        );
      } else {
        await api.unregisterHotkey();
        state = null;
      }
    }
    if (previous?.closeToTray != next.closeToTray) {
      await api.setCloseToTray(next.closeToTray);
    }
    if (previous?.runAtStartup != next.runAtStartup) {
      await api.setRunAtStartup(next.runAtStartup);
    }
  }
}
