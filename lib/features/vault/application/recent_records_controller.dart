import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/application/recent_records.dart';
import 'package:keykey/features/vault/data/recent_records_store.dart';

/// Açık oturum için son kullanılanlar deposunu kurar. `bootstrap` ve testler
/// doldurur.
final recentRecordsStoreFactoryProvider =
    Provider<RecentRecordsStore Function(VaultSession)>(
      (ref) => throw UnimplementedError('Son kullanılanlar deposu sağlanmadı.'),
    );

/// Son kullanılanların saati; testler değiştirir.
final recentRecordsClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final recentRecordsProvider =
    NotifierProvider<RecentRecordsController, RecentRecords>(
      RecentRecordsController.new,
    );

/// Bir kaydın kullanıldığını bildirir: ayrıntısı açıldı, bir alanı
/// kopyalandı, sitesi açıldı ya da otomatik doldurmada seçildi. Kasa
/// kilitliyse bir şey olmaz.
void markUsed(WidgetRef ref, Uint8List id, {bool otp = false}) =>
    ref.read(recentRecordsProvider.notifier).touch(id, otp: otp);

/// Kasayı hemen kilitleyecek yerler (otomatik doldurma) için: dokunuşu
/// diske yazdırır, en çok [limit] bekler. Yazım gecikirse doldurma
/// bekletilmez; dokunuş yalnızca kaybolur.
Future<void> markUsedBeforeLock(
  WidgetRef ref,
  Uint8List id, {
  Duration limit = const Duration(seconds: 1),
}) {
  final controller = ref.read(recentRecordsProvider.notifier)..touch(id);
  return controller.flush().timeout(limit, onTimeout: () {});
}

/// Kasa açılınca son kullanılanları yükler, kilitte bellekten siler.
/// Dokunuş belleği hemen değiştirir; yazım sıraya girer: aynı anda tek
/// yazım olur, sonuncusu en son durumu yazar.
class RecentRecordsController extends Notifier<RecentRecords> {
  RecentRecordsStore? _store;
  int _generation = 0;

  /// Yükleme bitmeden gelen dokunuşlar; yüklenen listeye yeniden uygulanır.
  List<({Uint8List id, bool otp, DateTime at})>? _early;

  Future<void> _loading = Future.value();
  Future<void>? _writing;
  bool _dirty = false;

  @override
  RecentRecords build() {
    _generation++;
    final vault = ref.read(vaultControllerProvider.notifier)
      ..addLockListener(_wipe);
    ref.onDispose(() {
      vault.removeLockListener(_wipe);
      _generation++;
    });
    final status = ref.watch(vaultControllerProvider);
    if (status is! VaultOpen) {
      _store = null;
      _early = null;
      return RecentRecords.empty;
    }
    final store = ref.read(recentRecordsStoreFactoryProvider)(status.session);
    _store = store;
    _early = [];
    _loading = _load(store, _generation);
    return RecentRecords.empty;
  }

  void _wipe() {
    _generation++;
    _store = null;
    _early = null;
    state = RecentRecords.empty;
  }

  Future<void> _load(RecentRecordsStore store, int generation) async {
    RecentRecords loaded;
    try {
      loaded = await store.load();
    } on Object {
      // Okunamadı (kilitlendi, disk hatası): liste boş başlar.
      loaded = RecentRecords.empty;
    }
    if (generation != _generation) return;
    final early = _early ?? const [];
    _early = null;
    for (final touch in early) {
      loaded = loaded.touch(touch.id, otp: touch.otp, at: touch.at);
    }
    state = loaded;
    if (early.isNotEmpty) _scheduleWrite();
  }

  void touch(Uint8List id, {bool otp = false}) {
    if (_store == null) return;
    final at = ref.read(recentRecordsClockProvider)();
    state = state.touch(id, otp: otp, at: at);
    final early = _early;
    if (early != null) {
      early.add((id: Uint8List.fromList(id), otp: otp, at: at));
      return;
    }
    _scheduleWrite();
  }

  /// Yükleme ve sıradaki yazımlar bitince döner. Kasayı hemen kilitleyen
  /// yerler (otomatik doldurma) dokunuşun diske yazılması için bekler.
  Future<void> flush() async {
    await _loading;
    for (var writing = _writing; writing != null; writing = _writing) {
      await writing;
    }
  }

  void _scheduleWrite() {
    if (_writing != null) {
      _dirty = true;
      return;
    }
    _writing = _write();
  }

  Future<void> _write() async {
    // İlk yazım bir sonraki olay turunda başlar; _writing önce atanır.
    await null;
    final generation = _generation;
    try {
      do {
        _dirty = false;
        final store = _store;
        if (store == null || generation != _generation) return;
        try {
          await store.save(state);
        } on Object {
          // Son kullanılanlar yardımcı bilgi; yazılamazsa bir sonraki
          // dokunuşta yeniden denenir.
          return;
        }
      } while (_dirty);
    } finally {
      _writing = null;
    }
  }
}
