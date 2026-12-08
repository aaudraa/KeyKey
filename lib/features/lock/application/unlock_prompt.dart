import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';

/// Windows: pencere açılınca ya da kısayolla doldurma başlayınca Hello
/// isteği bu kadar sonra açılır ki pencere önde olsun.
const arrivalPromptDelay = Duration(milliseconds: 300);

/// Windows'ta KeyKey Windows açılırken arka planda başladı (`--background`):
/// pencere gösterilmez, Hello da kendiliğinden sorulmaz. `main` kurar.
final startedInBackgroundProvider = Provider<bool>((ref) => false);

/// Windows: açılıştaki ilk kilit ekranı Hello'yu kendiliğinden sorar; sonraki
/// kilit ekranları sormaz, kullanıcı KeyKey'i kullanmak isteyince sorar
/// (güvenlik tasarımı, "Otomatik kilit"). Durum, açılış isteğinin henüz
/// kullanılmadığı.
final startupUnlockPromptProvider = NotifierProvider<StartupUnlockPrompt, bool>(
  StartupUnlockPrompt.new,
);

class StartupUnlockPrompt extends Notifier<bool> {
  @override
  bool build() {
    // Kasa bir kez açıldıysa artık açılış değildir. Sağlayıcıyı açılışta
    // AutoLockScope kurar ki bu dinleme baştan çalışsın.
    ref.listen(vaultControllerProvider, (_, next) {
      if (next is VaultOpen) state = false;
    });
    return !ref.watch(startedInBackgroundProvider) &&
        ref.read(vaultControllerProvider) is! VaultOpen;
  }

  /// Açılış isteği duruyorsa `true` döner ve onu kullanır.
  bool take() {
    final available = state;
    state = false;
    return available;
  }
}
