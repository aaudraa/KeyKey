import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/onboarding/data/remote_wipe_notice.dart';

/// Bayrağı saklayan depo. `bootstrap` dosyalı depoyu verir; testlerde
/// hiçbir şey yazılmaz.
final remoteWipeNoticeStoreProvider = Provider<RemoteWipeNoticeStore>(
  (ref) => const _NoRemoteWipeNoticeStore(),
);

/// Açılışta dosyadan okunan bayrak. `bootstrap` gerçek değeri verir.
final initialRemoteWipeNoticeProvider = Provider<bool>((ref) => false);

/// Kasa başka bir cihazın isteğiyle silindi mi: kurulum ekranı söyler.
final remoteWipeNoticeProvider =
    NotifierProvider<RemoteWipeNoticeController, bool>(
      RemoteWipeNoticeController.new,
    );

/// Bayrak silmeden önce konur, bu cihazda yeniden bir kasa açılınca kalkar.
/// Açılışta kasa kuruluysa (süreç silme bitmeden öldü) bayrak bayattır ve
/// kalkar. Tasarım: resources/docs/senkron-durdurma.md, "Kasanın silinmesi".
class RemoteWipeNoticeController extends Notifier<bool> {
  Future<void>? _clearing;

  @override
  bool build() {
    ref.listen(vaultControllerProvider, (_, next) {
      if (next is VaultOpen && state) unawaited(dismiss());
    });
    final initial = ref.read(initialRemoteWipeNoticeProvider);
    final vault = ref.read(vaultControllerProvider);
    if (initial && (vault is VaultLocked || vault is VaultOpen)) {
      _clearing = _clearStore();
      return false;
    }
    return initial;
  }

  /// Bayrağı koyar. Dosyaya yazılamazsa bilgi yalnızca bu oturumda görünür.
  Future<void> show() async {
    state = true;
    // Açılıştaki bayat bayrak silinirken yazılan yeni bayrak silinmesin.
    await _clearing;
    try {
      await ref.read(remoteWipeNoticeStoreProvider).write();
    } on Exception {
      // Bilgi bir sonraki açılışta gösterilmez; silme yine yapılır.
    }
  }

  Future<void> dismiss() async {
    state = false;
    await _clearStore();
  }

  Future<void> _clearStore() async {
    try {
      await ref.read(remoteWipeNoticeStoreProvider).clear();
    } on Exception {
      // Bir sonraki açılışta yeniden görünür; zararsız.
    }
  }
}

final class _NoRemoteWipeNoticeStore implements RemoteWipeNoticeStore {
  const new();

  @override
  Future<void> write() async {}

  @override
  Future<void> clear() async {}
}
