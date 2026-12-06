import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';

/// Kasa kullanıcı istemeden kilitlendi mi: kilit ekranı nedenini söyler.
final lockNoticeProvider = NotifierProvider<LockNoticeController, bool>(
  LockNoticeController.new,
);

/// Başka bir cihazın istediği silme yapılamayınca kasa kilitli kalır (silme
/// önce oturumu kapatır). Bayrak bu oturumda tutulur, kasa açılınca kalkar.
/// Kilit ekranı silmeyi anmaz: ekrana bakan kasanın sahibi olmayabilir ve
/// silmenin açılışta yeniden deneneceğini öğrenmemeli. Tasarım:
/// resources/docs/senkron-durdurma.md, "Kasanın silinmesi".
class LockNoticeController extends Notifier<bool> {
  @override
  bool build() {
    ref.listen(vaultControllerProvider, (_, next) {
      if (next is VaultOpen) state = false;
    });
    return false;
  }

  void show() => state = true;
}
