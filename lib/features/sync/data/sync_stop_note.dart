import 'dart:convert';
import 'dart:typed_data';

import 'package:keykey/core/backup/backup_codec.dart';
import 'package:keykey/core/crypto/associated_data.dart';
import 'package:sodium/sodium_sumo.dart';

/// Senkron klasöründe öteki cihazlara "dur" diyen not.
///
/// `keykey-dur-<cihaz>.keykey` yalnızca o cihazı, `keykey-dur-hepsi.keykey`
/// klasördeki bütün cihazları durdurur. [targets] hedef cihazların, not
/// yazılırken klasördeki son dosyalarının oluşturulma anını taşır; cihaz bunu
/// senkronu açtığı anla karşılaştırarak eski bir notu tanır. Tasarım:
/// resources/docs/senkron-durdurma.md.
final class SyncStopNote {
  const new({
    required this.by,
    required this.at,
    required this.wipe,
    required this.targets,
    this.byName,
  });

  static const allFileName = 'keykey-dur-hepsi.keykey';

  /// Cihaz notunun adı; grup 1 cihaz kimliği.
  static final deviceFile = RegExp(r'^keykey-dur-([0-9a-f]{6})\.keykey$');

  static String fileNameFor(String device) {
    if (!SyncInfo.devicePattern.hasMatch(device)) {
      throw ArgumentError.value(device, 'device', 'Geçersiz cihaz kimliği');
    }
    return 'keykey-dur-$device.keykey';
  }

  /// Notu yazan cihaz.
  final String by;
  final String? byName;
  final DateTime at;

  /// Hedeflenen cihazların kasası silinsin mi.
  final bool wipe;
  final Map<String, DateTime> targets;
}

/// [SyncStopNote]'u kasa anahtarından türetilen ayrı bir anahtarla mühürler.
///
/// Şifreli veri kasa kimliğine ve dosya adına bağlıdır: başka kasanın ya da
/// başka cihazın notu buraya taşınamaz. Anahtar korumalı bellekte tutulur,
/// işi bitince [dispose] çağrılmalıdır.
final class SyncStopNoteCipher {
  factory(SodiumSumo sodium, SecureKey vaultKey, Uint8List vaultId) =>
      SyncStopNoteCipher._(
        sodium,
        Uint8List.fromList(vaultId),
        sodium.crypto.kdfHkdfSha256.expand(
          masterKey: vaultKey,
          context: context,
          outLen: _keyLength,
        ),
      );

  new _(this._sodium, this._vaultId, this._key);

  static const context = 'keykey/v1/sync-stop';
  static const formatVersion = 1;

  static const _keyLength = 32;
  static const _contentVersion = 1;

  final SodiumSumo _sodium;
  final Uint8List _vaultId;
  final SecureKey _key;

  Aead get _aead => _sodium.crypto.aeadXChaCha20Poly1305IETF;

  /// Sürüm baytı `1` ‖ nonce ‖ şifreli metin.
  Uint8List seal(String fileName, SyncStopNote note) {
    final json = jsonEncode({
      'v': _contentVersion,
      'by': note.by,
      'byName': note.byName,
      'at': note.at.millisecondsSinceEpoch,
      'wipe': note.wipe,
      'targets': {
        for (final e in note.targets.entries)
          e.key: e.value.millisecondsSinceEpoch,
      },
    });
    final nonce = _sodium.randombytes.buf(_aead.nonceBytes);
    final cipherText = _aead.encrypt(
      message: Uint8List.fromList(utf8.encode(json)),
      nonce: nonce,
      key: _key,
      additionalData: _associatedData(fileName),
    );
    return Uint8List(1 + nonce.length + cipherText.length)
      ..[0] = formatVersion
      ..setAll(1, nonce)
      ..setAll(1 + nonce.length, cipherText);
  }

  /// Bozuk, değiştirilmiş, başka bir ada ya da kasaya ait, bilinmeyen sürümlü
  /// ya da içeriği geçersizse `null`.
  SyncStopNote? open(String fileName, Uint8List blob) {
    final nonceEnd = 1 + _aead.nonceBytes;
    if (blob.length < nonceEnd + _aead.aBytes || blob[0] != formatVersion) {
      return null;
    }
    final Uint8List plain;
    try {
      plain = _aead.decrypt(
        cipherText: Uint8List.sublistView(blob, nonceEnd),
        nonce: Uint8List.sublistView(blob, 1, nonceEnd),
        key: _key,
        additionalData: _associatedData(fileName),
      );
    } on SodiumException {
      return null;
    }
    try {
      return _parse(jsonDecode(utf8.decode(plain)));
    } on FormatException {
      return null;
    }
  }

  void dispose() => _key.dispose();

  Uint8List _associatedData(String fileName) =>
      buildAssociatedData([context, _vaultId, fileName]);

  /// `DateTime`'ın taşıyabildiği aralık (±10^8 gün); dışı RangeError verir.
  static bool _inRange(int ms) => ms.abs() <= 8640000000000000;

  static SyncStopNote? _parse(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final by = json['by'];
    final byName = json['byName'];
    final at = json['at'];
    final wipe = json['wipe'];
    final targets = json['targets'];
    if (json['v'] != _contentVersion ||
        by is! String ||
        !SyncInfo.devicePattern.hasMatch(by) ||
        (byName != null && byName is! String) ||
        at is! int ||
        !_inRange(at) ||
        wipe is! bool ||
        targets is! Map<String, Object?>) {
      return null;
    }
    final parsed = <String, DateTime>{};
    for (final MapEntry(:key, :value) in targets.entries) {
      if (!SyncInfo.devicePattern.hasMatch(key) ||
          value is! int ||
          !_inRange(value)) {
        return null;
      }
      parsed[key] = DateTime.fromMillisecondsSinceEpoch(value);
    }
    return SyncStopNote(
      by: by,
      byName: byName as String?,
      at: DateTime.fromMillisecondsSinceEpoch(at),
      wipe: wipe,
      targets: parsed,
    );
  }
}
