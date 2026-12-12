import 'package:sodium/sodium_sumo.dart';

/// Argon2id'nin libsodium'da hata döndürmesini taklit eder (örneğin bellek
/// ayrılamadığında). `PasswordKdf.deriveKey` Argon2id'yi `runIsolated` ile
/// çalıştırır; gerçek libsodium'da hata isolate'ten [SodiumException] olarak
/// döner (`password_kdf_test.dart` bunu gerçek kitaplıkla denetliyor).
///
/// Argon2id'ye kadar başka bir üye çağrılırsa test `NoSuchMethodError` ile
/// düşer; böylece Argon2id'den önce kripto kullanılmadığı da görülür.
final class KdfFailingSodium implements SodiumSumo {
  /// `runIsolated` kaç kez çağrıldı.
  int runs = 0;

  /// Argon2id "çalışırken", hata dönmeden önce çağrılır.
  Future<void> Function()? onRun;

  @override
  Future<T> runIsolated<T>(
    SodiumIsolateCallback<T> callback, {
    List<SecureKey> secureKeys = const [],
    List<KeyPair> keyPairs = const [],
  }) async {
    runs++;
    await onRun?.call();
    throw SodiumException();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
