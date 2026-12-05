import 'dart:typed_data';

import 'package:keykey/core/crypto/device_secret_cipher.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/vault/application/recent_records.dart';
import 'package:sodium/sodium_sumo.dart';

/// Son kullanılanlar bu cihazın sırlarında (`device_secrets`), kasa
/// anahtarından türetilen cihaz sırrı anahtarıyla şifreli. Yedeğe ve
/// senkron dosyasına girmez; kasa değiştirilince silinir. Tasarım: güvenlik
/// tasarımı belgesinin Depolama bölümü.
interface class RecentRecordsStore {
  new({required this._store, required this._session, required this._sodium});

  final VaultStore _store;
  final VaultSession _session;
  final SodiumSumo _sodium;

  static const secretName = 'son-kullanilanlar';

  /// Satır yoksa ya da çözülemezse (başka kasa, bozuk) boş liste.
  Future<RecentRecords> load() async {
    final blob = await _store.readDeviceSecret(secretName);
    if (blob == null) return RecentRecords.empty;
    final cipher = _cipher();
    final Uint8List? plain;
    try {
      plain = cipher.decrypt(secretName, blob);
    } finally {
      cipher.dispose();
    }
    if (plain == null) return RecentRecords.empty;
    try {
      return RecentRecords.decode(plain);
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }

  Future<void> save(RecentRecords value) async {
    final plain = value.encode();
    final cipher = _cipher();
    final Uint8List blob;
    try {
      blob = cipher.encrypt(secretName, plain);
    } finally {
      cipher.dispose();
      plain.fillRange(0, plain.length, 0);
    }
    await _store.writeDeviceSecret(secretName, blob);
  }

  DeviceSecretCipher _cipher() =>
      DeviceSecretCipher(_sodium, _session.vaultKey, _session.header.vaultId);
}
