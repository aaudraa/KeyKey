import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Bir kaydın son kullanılışı.
@immutable
final class RecentUse {
  const new({required this.id, required this.usedAt});

  final Uint8List id;
  final DateTime usedAt;

  @override
  bool operator ==(Object other) =>
      other is RecentUse &&
      listEquals(other.id, id) &&
      other.usedAt.isAtSameMomentAs(usedAt);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(id), usedAt.millisecondsSinceEpoch);
}

/// Son kullanılan kayıtlar ve 2FA hesapları, en yenisi başta (tasarım
/// belgesi, "Ana sayfa"). Yalnızca bu cihazda, kasa anahtarıyla şifreli
/// tutulur; yedeğe ve senkron dosyasına girmez.
///
/// İki liste ayrıdır: sık kopyalanan 2FA kodları kayıt listesini itmez.
@immutable
final class RecentRecords {
  const new({this.vault = const [], this.otps = const []});

  /// Bozuk ya da tanınmayan girdi [empty] verir.
  factory decode(Uint8List bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, Object?> || json['v'] != _version) return empty;
      final vault = _uses(json['vault'], vaultLimit);
      final otps = _uses(json['otp'], otpLimit);
      if (vault == null || otps == null) return empty;
      return RecentRecords(vault: vault, otps: otps);
    } on FormatException {
      return empty;
    }
  }

  static const empty = RecentRecords();

  static const vaultLimit = 20;
  static const otpLimit = 10;
  static const _version = 1;

  /// Parola, kart ve notlar.
  final List<RecentUse> vault;
  final List<RecentUse> otps;

  /// [id] listenin başına gelir; eski yeri silinir, sınırı aşan en eski
  /// düşer.
  RecentRecords touch(Uint8List id, {required bool otp, required DateTime at}) {
    // Diskte milisaniye tutulur; bellekteki de aynı olsun.
    final use = RecentUse(
      id: Uint8List.fromList(id),
      usedAt: DateTime.fromMillisecondsSinceEpoch(
        at.millisecondsSinceEpoch,
        isUtc: true,
      ),
    );
    List<RecentUse> moved(List<RecentUse> uses, int limit) => [
      use,
      ...uses.where((old) => !listEquals(old.id, id)),
    ].take(limit).toList(growable: false);
    return otp
        ? RecentRecords(vault: vault, otps: moved(otps, otpLimit))
        : RecentRecords(vault: moved(vault, vaultLimit), otps: otps);
  }

  /// Artık olmayan (silinmiş) kayıtlar düşer.
  RecentRecords retainWhere(bool Function(Uint8List id) exists) =>
      RecentRecords(
        vault: [
          for (final use in vault)
            if (exists(use.id)) use,
        ],
        otps: [
          for (final use in otps)
            if (exists(use.id)) use,
        ],
      );

  /// JSON: `{"v":1,"vault":[["<hex>",<ms>]…],"otp":[…]}`.
  Uint8List encode() {
    List<Object> entries(List<RecentUse> uses) => [
      for (final use in uses) [_hex(use.id), use.usedAt.millisecondsSinceEpoch],
    ];
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'v': _version,
          'vault': entries(vault),
          'otp': entries(otps),
        }),
      ),
    );
  }

  static List<RecentUse>? _uses(Object? value, int limit) {
    if (value is! List<Object?>) return null;
    final uses = <RecentUse>[];
    for (final entry in value.take(limit)) {
      if (entry is! List<Object?> || entry.length != 2) return null;
      final [hex, ms] = entry;
      if (hex is! String || ms is! int) return null;
      final id = _parseHex(hex);
      if (id == null) return null;
      uses.add(
        RecentUse(
          id: id,
          usedAt: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
        ),
      );
    }
    return uses;
  }

  static String _hex(Uint8List bytes) =>
      [for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')].join();

  static final _hexPattern = RegExp(r'^(?:[0-9a-f]{2})+$');

  static Uint8List? _parseHex(String text) {
    if (!_hexPattern.hasMatch(text)) return null;
    return Uint8List.fromList([
      for (var i = 0; i < text.length; i += 2)
        int.parse(text.substring(i, i + 2), radix: 16),
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is RecentRecords &&
      listEquals(other.vault, vault) &&
      listEquals(other.otps, otps);

  @override
  int get hashCode => Object.hash(Object.hashAll(vault), Object.hashAll(otps));
}
