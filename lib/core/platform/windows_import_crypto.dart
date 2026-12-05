import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:keykey/features/authenticator/data/import/aes_gcm.dart';
import 'package:keykey/features/authenticator/data/import/import_result.dart';
import 'package:keykey/features/backup/data/import/kdbx/kdbx_exception.dart';
import 'package:keykey/features/backup/data/import/kdbx/kdbx_kdf.dart';

/// Windows'ta içe aktarma kriptosu: `keykey.exe`'nin dışa açtığı C
/// fonksiyonları (`windows/runner/import_crypto.c`), FFI ile. Argon2 ve
/// AES-KDF saniyeler sürebildiği için her çağrı ayrı bir isolate'te çalışır;
/// arayüz donmaz. Android'de aynı iş Pigeon köprüsüyle yapılır.
final class WindowsAesGcm implements AesGcmDecrypter {
  const new();

  @override
  Future<Uint8List?> decrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List cipherTextWithTag,
  }) async {
    if (key.length != 32) {
      throw const InvalidImportException('Şifre çözülemedi.');
    }
    // Etiketten kısa veri: Android'deki gibi "çözülemedi" (yanlış parola ya
    // da bozuk dosya).
    if (cipherTextWithTag.length < 16) return null;
    final (code, plain) = await Isolate.run(
      () => _gcmDecrypt(key, nonce, cipherTextWithTag),
    );
    return switch (code) {
      _ok => plain,
      _badTag => null,
      _ => throw const InvalidImportException('Şifre çözülemedi.'),
    };
  }
}

/// KeePass anahtar türetmesi: AES-KDF Windows'un CNG'siyle, Argon2
/// başvuru koduyla.
final class WindowsKdbxKdf implements KdbxKdf {
  const new();

  @override
  Future<Uint8List> aesKdf({
    required Uint8List key,
    required Uint8List seed,
    required int rounds,
  }) async {
    if (key.length != 32 || seed.length != 32 || rounds < 0) {
      throw const KdbxCorrupt();
    }
    final (code, out) = await Isolate.run(() => _aesKdf(key, seed, rounds));
    return switch (code) {
      _ok => out!,
      _outOfMemory => throw const KdbxOutOfMemory(),
      _ => throw const KdbxDeviceFailure(),
    };
  }

  @override
  Future<Uint8List> argon2({
    required Argon2Type type,
    required Uint8List password,
    required Uint8List salt,
    required int iterations,
    required int memoryKiB,
    required int parallelism,
    required int version,
    Uint8List? secret,
    Uint8List? associatedData,
  }) async {
    final typeCode = type == Argon2Type.d ? 0 : 2;
    final (code, out) = await Isolate.run(
      () => _argon2(
        typeCode,
        password,
        salt,
        iterations,
        memoryKiB,
        parallelism,
        version,
        secret,
        associatedData,
      ),
    );
    return switch (code) {
      _ok => out!,
      _argon2MemoryAllocationError => throw const KdbxOutOfMemory(),
      _argon2ThreadFail => throw const KdbxDeviceFailure(),
      // Dosyadan gelen geçersiz parametre ya da başka Argon2 hatası.
      _ => throw const KdbxCorrupt(),
    };
  }
}

const _ok = 0;
const _badTag = 1;
const _outOfMemory = 3;
const _argon2MemoryAllocationError = -22;
const _argon2ThreadFail = -33;

typedef _GcmNative = Int32 Function(
  Pointer<Uint8>,
  Pointer<Uint8>,
  Uint32,
  Pointer<Uint8>,
  Uint32,
  Pointer<Uint8>,
);
typedef _Gcm = int Function(
  Pointer<Uint8>,
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
);
typedef _AesKdfNative = Int32 Function(
  Pointer<Uint8>,
  Pointer<Uint8>,
  Uint64,
  Pointer<Uint8>,
);
typedef _AesKdf = int Function(
  Pointer<Uint8>,
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
);
typedef _Argon2Native = Int32 Function(
  Int32,
  Pointer<Uint8>,
  Uint32,
  Pointer<Uint8>,
  Uint32,
  Uint32,
  Uint32,
  Uint32,
  Uint32,
  Pointer<Uint8>,
  Uint32,
  Pointer<Uint8>,
  Uint32,
  Pointer<Uint8>,
);
typedef _Argon2 = int Function(
  int,
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
  int,
  int,
  int,
  int,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
  int,
  Pointer<Uint8>,
);

/// Yerel bellekteki kopyalar; [free] hepsini sıfırlayıp bırakır.
final class _Native {
  final _blocks = <(Pointer<Uint8>, int)>[];

  Pointer<Uint8> copy(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return nullptr;
    final pointer = alloc(bytes.length);
    pointer.asTypedList(bytes.length).setAll(0, bytes);
    return pointer;
  }

  Pointer<Uint8> alloc(int length) {
    final pointer = calloc<Uint8>(length);
    _blocks.add((pointer, length));
    return pointer;
  }

  void free() {
    for (final (pointer, length) in _blocks) {
      pointer.asTypedList(length).fillRange(0, length, 0);
      calloc.free(pointer);
    }
    _blocks.clear();
  }
}

(int, Uint8List?) _gcmDecrypt(
  Uint8List key,
  Uint8List nonce,
  Uint8List cipherTextWithTag,
) {
  final function = DynamicLibrary.executable().lookupFunction<_GcmNative, _Gcm>(
    'keykey_aes_gcm_decrypt',
  );
  final native = _Native();
  try {
    final plainLength = cipherTextWithTag.length - 16;
    final out = native.alloc(plainLength == 0 ? 1 : plainLength);
    final code = function(
      native.copy(key),
      native.copy(nonce),
      nonce.length,
      native.copy(cipherTextWithTag),
      cipherTextWithTag.length,
      out,
    );
    return (
      code,
      code == _ok ? Uint8List.fromList(out.asTypedList(plainLength)) : null,
    );
  } finally {
    native.free();
  }
}

(int, Uint8List?) _aesKdf(Uint8List key, Uint8List seed, int rounds) {
  final function = DynamicLibrary.executable()
      .lookupFunction<_AesKdfNative, _AesKdf>('keykey_kdbx_aes_kdf');
  final native = _Native();
  try {
    final out = native.alloc(32);
    final code = function(native.copy(key), native.copy(seed), rounds, out);
    return (code, code == _ok ? Uint8List.fromList(out.asTypedList(32)) : null);
  } finally {
    native.free();
  }
}

(int, Uint8List?) _argon2(
  int type,
  Uint8List password,
  Uint8List salt,
  int iterations,
  int memoryKiB,
  int parallelism,
  int version,
  Uint8List? secret,
  Uint8List? associatedData,
) {
  // Dosyadan gelen değerler; uint32'ye sığmayanlar C'ye geçmeden reddedilir.
  bool fits(int value) => value >= 0 && value <= 0xffffffff;
  if (![iterations, memoryKiB, parallelism, version].every(fits)) {
    return (-25, null); // ARGON2_INCORRECT_PARAMETER
  }
  final function = DynamicLibrary.executable()
      .lookupFunction<_Argon2Native, _Argon2>('keykey_kdbx_argon2');
  final native = _Native();
  try {
    final out = native.alloc(32);
    final code = function(
      type,
      native.copy(password),
      password.length,
      native.copy(salt),
      salt.length,
      iterations,
      memoryKiB,
      parallelism,
      version,
      native.copy(secret),
      secret?.length ?? 0,
      native.copy(associatedData),
      associatedData?.length ?? 0,
      out,
    );
    return (code, code == _ok ? Uint8List.fromList(out.asTypedList(32)) : null);
  } finally {
    native.free();
  }
}
