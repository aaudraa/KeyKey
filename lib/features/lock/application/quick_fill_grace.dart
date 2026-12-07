import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/features/lock/application/lock_clock.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';

final quickFillGraceProvider = NotifierProvider<QuickFillGrace, LockInstant?>(
  QuickFillGrace.new,
);

/// Kısayolla kilit açıldıktan (kasa zaten açıksa ilk kısayol
/// doldurmasından) sonraki 2 dakika: pencere gizli de olsa kasa açık kalır,
/// iki sayfalı girişler tek onayla geçer. Süre uzamaz ve bir kilit
/// açılışında bir kez verilir; kasa kilitlenince biter. Win+L, ekran ve
/// uyku yine hemen kilitler (onlar bu süreye bakmaz). Tasarım: `resources/docs/masaustu-doldurma.md`, "Seçim
/// penceresi"; proje sahibinin kararı (2026-12-07).
final class QuickFillGrace extends Notifier<LockInstant?> {
  static const duration = Duration(minutes: 2);

  @override
  LockInstant? build() {
    final vault = ref.read(vaultControllerProvider.notifier)
      ..addLockListener(clear);
    ref.onDispose(() => vault.removeLockListener(clear));
    return null;
  }

  LockClock get _clock => ref.read(lockClockProvider);

  bool get active {
    final since = state;
    return since != null && !_clock.hasPassed(since, duration);
  }

  /// Sürenin kalanı: iki saatten hangisi daha çok ilerlediyse ona göre.
  Duration get remaining {
    final since = state;
    if (since == null || !active) return Duration.zero;
    final wall = _clock.now().difference(since.wall);
    final monotonic = _clock.elapsed() - since.monotonic;
    return duration - (wall > monotonic ? wall : monotonic);
  }

  /// Kilit açıldıktan sonra yalnızca bir kez başlar: süre etkinse de
  /// bittiyse de dokunmaz, yoksa doldurmalarla zincirlenip Hello'suz
  /// uzardı. Kasa kilitlenince ([clear]) yeniden başlayabilir.
  void start() {
    if (state != null) return;
    state = _clock.read();
  }

  void clear() => state = null;
}
