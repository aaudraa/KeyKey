import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/vault/application/recent_records.dart';

Uint8List _id(int n) => Uint8List.fromList(List.filled(16, 0)..[15] = n);

List<int> _ns(List<RecentUse> uses) => [for (final use in uses) use.id[15]];

void main() {
  final t0 = DateTime.utc(2026, 12, 5, 1);

  test('yeni kullanım başa gelir, aynı kimlik tek kez', () {
    final recents = RecentRecords.empty
        .touch(_id(1), otp: false, at: t0)
        .touch(_id(2), otp: false, at: t0.add(const Duration(minutes: 1)))
        .touch(_id(1), otp: false, at: t0.add(const Duration(minutes: 2)));
    expect(_ns(recents.vault), [1, 2]);
    expect(recents.vault.first.usedAt, t0.add(const Duration(minutes: 2)));
    expect(recents.otps, isEmpty);
  });

  test('21. kayıt en eskiyi düşürür', () {
    var recents = RecentRecords.empty;
    for (var i = 1; i <= 21; i++) {
      recents = recents.touch(_id(i), otp: false, at: t0);
    }
    expect(recents.vault, hasLength(RecentRecords.vaultLimit));
    expect(_ns(recents.vault).first, 21);
    expect(_ns(recents.vault), isNot(contains(1)));
  });

  test('2FA dokunuşları kayıt listesini itmez', () {
    var recents = RecentRecords.empty;
    for (var i = 1; i <= 20; i++) {
      recents = recents.touch(_id(i), otp: false, at: t0);
    }
    for (var i = 100; i < 111; i++) {
      recents = recents.touch(_id(i), otp: true, at: t0);
    }
    expect(recents.vault, hasLength(20));
    expect(recents.otps, hasLength(RecentRecords.otpLimit));
    expect(_ns(recents.otps).first, 110);
  });

  test('retainWhere silinenleri düşürür', () {
    final recents = RecentRecords.empty
        .touch(_id(1), otp: false, at: t0)
        .touch(_id(2), otp: false, at: t0)
        .touch(_id(3), otp: true, at: t0)
        .retainWhere((id) => id[15] != 2 && id[15] != 3);
    expect(_ns(recents.vault), [1]);
    expect(recents.otps, isEmpty);
  });

  test('encode/decode gidiş-dönüş, biçim JSON', () {
    final recents = RecentRecords.empty
        .touch(_id(1), otp: false, at: t0)
        .touch(_id(7), otp: true, at: t0.add(const Duration(seconds: 5)));
    final bytes = recents.encode();
    final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    expect(json['v'], 1);
    expect(json['vault'], [
      ['00000000000000000000000000000001', t0.millisecondsSinceEpoch],
    ]);
    final back = RecentRecords.decode(bytes);
    expect(back, recents);
    expect(back.otps.single.usedAt.isUtc, isTrue);
  });

  for (final (name, text) in [
    ('JSON değil', 'olmaz'),
    ('sürüm yanlış', '{"v":2,"vault":[],"otp":[]}'),
    ('kimlik onaltılık değil', '{"v":1,"vault":[["zz",1]],"otp":[]}'),
    ('zaman sayı değil', '{"v":1,"vault":[["0a","x"]],"otp":[]}'),
    ('liste değil', '{"v":1,"vault":{},"otp":[]}'),
  ]) {
    test('bozuk girdi ($name) boş', () {
      expect(
        RecentRecords.decode(Uint8List.fromList(utf8.encode(text))),
        RecentRecords.empty,
      );
    });
  }

  test('çözülen liste sınırı aşmaz', () {
    final entries = [
      for (var i = 0; i < 30; i++) [i.toRadixString(16).padLeft(2, '0'), i],
    ];
    final text = jsonEncode({'v': 1, 'vault': entries, 'otp': entries});
    final recents = RecentRecords.decode(Uint8List.fromList(utf8.encode(text)));
    expect(recents.vault, hasLength(RecentRecords.vaultLimit));
    expect(recents.otps, hasLength(RecentRecords.otpLimit));
  });
}
