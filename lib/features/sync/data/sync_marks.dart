import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/crypto/device_secret_cipher.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:sodium/sodium_sumo.dart';

/// Senkronu başka bir cihazın durdurduğu: ayarlar ekranında gösterilir.
final class SyncStopped {
  const new({required this.by, required this.at, this.byName});

  final String by;
  final DateTime at;
  final String? byName;
}

/// Senkronla ilgili, yalnızca bu cihazda kalan iki işaret: senkronun bu
/// cihazda açıldığı an (eski dur notlarını tanımak için) ve son durmanın
/// nedeni. Cihaz sırrı olarak şifreli tutulur; yedeğe ve senkron dosyasına
/// girmez. Tasarım: resources/docs/senkron-durdurma.md.
class SyncMarks {
  new({required this._store, required this._session, required this._sodium});

  final VaultStore _store;
  final VaultSession _session;
  final SodiumSumo _sodium;

  static const enabledName = 'senkron-acildi';
  static const stoppedName = 'senkron-durdu';

  /// Yoksa ya da çözülemiyorsa `null` (1.17'den önce açılmış senkron).
  Future<DateTime?> readEnabledAt() async {
    final json = await _read(enabledName);
    final at = json?['at'];
    return at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null;
  }

  Future<void> writeEnabledAt(DateTime at) =>
      _write(enabledName, {'at': at.millisecondsSinceEpoch});

  Future<SyncStopped?> readStopped() async {
    final json = await _read(stoppedName);
    if (json == null) return null;
    final by = json['by'];
    final byName = json['byName'];
    final at = json['at'];
    if (by is! String || at is! int || (byName != null && byName is! String)) {
      return null;
    }
    return SyncStopped(
      by: by,
      byName: byName as String?,
      at: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }

  Future<void> writeStopped(SyncStopped value) => _write(stoppedName, {
    'by': value.by,
    'byName': value.byName,
    'at': value.at.millisecondsSinceEpoch,
  });

  Future<void> clearStopped() => _store.deleteDeviceSecret(stoppedName);

  Future<Map<String, Object?>?> _read(String name) async {
    final blob = await _store.readDeviceSecret(name);
    if (blob == null) return null;
    final cipher = _cipher();
    final Uint8List? plain;
    try {
      plain = cipher.decrypt(name, blob);
    } finally {
      cipher.dispose();
    }
    if (plain == null) return null;
    try {
      final json = jsonDecode(utf8.decode(plain));
      return json is Map<String, Object?> ? json : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> _write(String name, Map<String, Object?> json) async {
    final cipher = _cipher();
    final Uint8List blob;
    try {
      blob = cipher.encrypt(
        name,
        Uint8List.fromList(utf8.encode(jsonEncode(json))),
      );
    } finally {
      cipher.dispose();
    }
    await _store.writeDeviceSecret(name, blob);
  }

  DeviceSecretCipher _cipher() =>
      DeviceSecretCipher(_sodium, _session.vaultKey, _session.header.vaultId);
}

/// Oturuma bağlı [SyncMarks]; bootstrap sağlar.
final syncMarksProvider = Provider<SyncMarks Function(VaultSession)>(
  (ref) => throw UnimplementedError('Senkron işaretleri sağlanmadı.'),
);
