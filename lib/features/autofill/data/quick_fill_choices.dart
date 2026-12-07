import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/crypto/device_secret_cipher.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:sodium/sodium_sumo.dart';

typedef _Entry = ({String key, Uint8List id, int time});

/// Kısayolla doldurmada hangi pencerede hangi kaydın seçildiği.
///
/// Yalnızca bu cihazda, kasa anahtarından türetilen anahtarla şifreli
/// (`device_secrets`); yedeğe ve senkrona girmez. Tasarım:
/// `resources/docs/masaustu-doldurma.md`, "Öneri (tahmin)".
final class QuickFillChoices {
  new(this._store, this._sodium);

  static const secretName = 'quick_fill_choices';
  static const maxEntries = 200;

  final VaultStore _store;
  final SodiumSumo _sodium;

  Future<Uint8List?> lastFor(VaultSession session, String key) async {
    for (final entry in await _read(session)) {
      if (entry.key == key) return entry.id;
    }
    return null;
  }

  Future<void> remember(
    VaultSession session,
    String key,
    Uint8List loginId,
  ) async {
    final entries = [
      (key: key, id: Uint8List.fromList(loginId), time: _now()),
      for (final entry in await _read(session))
        if (entry.key != key) entry,
    ]..sort((a, b) => b.time.compareTo(a.time));
    await _write(session, entries.take(maxEntries).toList());
  }

  Future<void> forgetLogin(VaultSession session, Uint8List loginId) async {
    final entries = await _read(session);
    final kept = [
      for (final entry in entries)
        if (!listEquals(entry.id, loginId)) entry,
    ];
    if (kept.length != entries.length) await _write(session, kept);
  }

  int _now() => DateTime.now().millisecondsSinceEpoch;

  DeviceSecretCipher _cipher(VaultSession session) =>
      DeviceSecretCipher(_sodium, session.vaultKey, session.header.vaultId);

  /// Okunamayan ya da başka kasaya ait depo boş sayılır; üstüne yazılır.
  Future<List<_Entry>> _read(VaultSession session) async {
    final blob = await _store.readDeviceSecret(secretName);
    if (blob == null) return [];
    final cipher = _cipher(session);
    final Uint8List? plain;
    try {
      plain = cipher.decrypt(secretName, blob);
    } finally {
      cipher.dispose();
    }
    if (plain == null) return [];
    try {
      final root = jsonDecode(utf8.decode(plain));
      if (root is! Map || root['v'] != 1 || root['e'] is! List) return [];
      return [
        for (final item in root['e'] as List)
          if (item case {
            'k': final String key,
            'id': final String id,
            't': final int time,
          })
            (key: key, id: base64Decode(id), time: time),
      ];
    } on FormatException {
      return [];
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }

  Future<void> _write(VaultSession session, List<_Entry> entries) async {
    final plain = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'v': 1,
          'e': [
            for (final entry in entries)
              {'k': entry.key, 'id': base64Encode(entry.id), 't': entry.time},
          ],
        }),
      ),
    );
    final cipher = _cipher(session);
    try {
      await _store.writeDeviceSecret(
        secretName,
        cipher.encrypt(secretName, plain),
      );
    } finally {
      cipher.dispose();
      plain.fillRange(0, plain.length, 0);
    }
  }
}

/// `bootstrap` Windows'ta kurar; Android'de ve kasa deposu yokken `null`.
final quickFillChoicesProvider = Provider<QuickFillChoices?>((ref) => null);
