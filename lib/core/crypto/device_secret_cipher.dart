import 'dart:typed_data';

import 'package:keykey/core/crypto/associated_data.dart';
import 'package:sodium/sodium_sumo.dart';

/// Yalnızca bu cihazda duran sırları (ör. masaüstündeki Drive yenileme
/// belirteci) kasa anahtarından türetilen ayrı bir anahtarla şifreler.
///
/// Şifreli veri kasa kimliğine ve sırrın adına bağlıdır. Bu sırlar yedeğe ve
/// senkron dosyasına girmez. Anahtar korumalı bellekte tutulur, işi bitince
/// [dispose] çağrılmalıdır. Tasarım: güvenlik tasarımı belgesinin Depolama
/// bölümü.
final class DeviceSecretCipher {
  factory(SodiumSumo sodium, SecureKey vaultKey, Uint8List vaultId) =>
      DeviceSecretCipher._(
        sodium,
        Uint8List.fromList(vaultId),
        sodium.crypto.kdfHkdfSha256.expand(
          masterKey: vaultKey,
          context: context,
          outLen: _keyLength,
        ),
      );

  new _(this._sodium, this._vaultId, this._key);

  static const context = 'keykey/v1/device-secrets';
  static const formatVersion = 1;

  static const _keyLength = 32;
  static const _label = 'keykey/v1/device-secret';

  final SodiumSumo _sodium;
  final Uint8List _vaultId;
  final SecureKey _key;

  Aead get _aead => _sodium.crypto.aeadXChaCha20Poly1305IETF;

  /// Sürüm baytı `1` ‖ nonce ‖ şifreli metin.
  Uint8List encrypt(String name, Uint8List plainText) {
    final nonce = _sodium.randombytes.buf(_aead.nonceBytes);
    final cipherText = _aead.encrypt(
      message: plainText,
      nonce: nonce,
      key: _key,
      additionalData: _associatedData(name),
    );
    return Uint8List(1 + nonce.length + cipherText.length)
      ..[0] = formatVersion
      ..setAll(1, nonce)
      ..setAll(1 + nonce.length, cipherText);
  }

  /// Bozuk, değiştirilmiş ya da başka bir ada veya kasaya aitse `null`.
  Uint8List? decrypt(String name, Uint8List blob) {
    final nonceEnd = 1 + _aead.nonceBytes;
    if (blob.length < nonceEnd + _aead.aBytes || blob[0] != formatVersion) {
      return null;
    }
    try {
      return _aead.decrypt(
        cipherText: Uint8List.sublistView(blob, nonceEnd),
        nonce: Uint8List.sublistView(blob, 1, nonceEnd),
        key: _key,
        additionalData: _associatedData(name),
      );
    } on SodiumException {
      return null;
    }
  }

  void dispose() => _key.dispose();

  Uint8List _associatedData(String name) {
    if (name.isEmpty) throw ArgumentError.value(name, 'name', 'Boş olamaz');
    return buildAssociatedData([_label, _vaultId, name]);
  }
}
