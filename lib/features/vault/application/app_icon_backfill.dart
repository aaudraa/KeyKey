import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/app_packages.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';

/// Ana uygulama açıkken bağlı uygulamaların simgelerini kayda ekler.
///
/// Simge kayıtla şifreli taşındığı için masaüstünde ve uygulama telefondan
/// kaldırılınca da görünür (proje sahibi, 2026-12-04: telefonda bağlanan
/// uygulamaların logoları bilgisayarda gelmiyordu). Yalnızca simgesi
/// olmayan bağlı uygulamalara bakılır; her paket oturumda bir kez sorulur,
/// kurulu olmayan uygulama yeniden sorulmaz. Yazım zamanı yalnızca 1 ms
/// ilerletir ([LoginsController.attachAppIcons]).
final Provider<void> appIconBackfillProvider = Provider.autoDispose<void>((
  ref,
) {
  final backfill = _AppIconBackfill(ref, ref.watch(appPackagesProvider));
  ref
    ..onDispose(backfill.dispose)
    ..listen(loginsControllerProvider, (_, next) {
      if (next is LoginsLoaded) backfill.schedule();
    }, fireImmediately: true);
});

final class _AppIconBackfill {
  new(this._ref, this._packages);

  final Ref _ref;
  final AppPackages _packages;

  /// Paket adına göre okunan simge; `null` uygulamanın burada olmadığını
  /// söyler.
  final _icons = <String, Uint8List?>{};
  bool _running = false;
  bool _pending = false;
  bool _disposed = false;

  void schedule() {
    if (_running) {
      _pending = true;
      return;
    }
    unawaited(_run());
  }

  void dispose() => _disposed = true;

  Future<void> _run() async {
    _running = true;
    try {
      do {
        _pending = false;
        await _pass();
      } while (_pending && !_disposed);
    } on Object {
      // Kasa kilitlendi ya da yazım başarısız: simge yalnızca görünüş
      // içindir, bir sonraki açılışta yeniden denenir.
    } finally {
      _running = false;
    }
  }

  Future<void> _pass() async {
    final state = _ref.read(loginsControllerProvider);
    if (state is! LoginsLoaded) return;
    for (final item in state.items) {
      if (_disposed) return;
      // Çöp kutusundakine yazılmaz: 1 ms'lik ilerleme başka cihazın kalıcı
      // silmesini yenip kaydı geri getirebilir.
      if (item.content.trashedAt != null) continue;
      final icons = <String, Uint8List>{};
      for (final app in item.content.apps) {
        if (app.icon != null) continue;
        final icon = await _iconOf(app.packageName);
        if (icon != null) icons[app.packageName] = icon;
      }
      if (icons.isEmpty || _disposed) continue;
      await _ref
          .read(loginsControllerProvider.notifier)
          .attachAppIcons(item, icons);
    }
  }

  Future<Uint8List?> _iconOf(String packageName) async {
    if (_icons.containsKey(packageName)) return _icons[packageName];
    Uint8List? icon;
    try {
      icon = await _packages.recordIcon(packageName);
    } on Object {
      icon = null;
    }
    if (icon != null && !LoginApp.isValidIcon(icon)) icon = null;
    return _icons[packageName] = icon;
  }
}
