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
/// Tasarım: resources/docs/senkron-durdurma.md, "Kasanın silinmesi".
class RemoteWipeNoticeController extends Notifier<bool> {
  @override
  bool build() {
    ref.listen(vaultControllerProvider, (_, next) {
      if (next is VaultOpen && state) unawaited(dismiss());
    });
    return ref.read(initialRemoteWipeNoticeProvider);
  }

  /// Bayrağı koyar. Dosyaya yazılamazsa bilgi yalnızca bu oturumda görünür.
  Future<void> show() async {
    state = true;
    try {
      await ref.read(remoteWipeNoticeStoreProvider).write();
    } on Exception {
      // Bilgi bir sonraki açılışta gösterilmez; silme yine yapılır.
    }
  }

  Future<void> dismiss() async {
    state = false;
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
