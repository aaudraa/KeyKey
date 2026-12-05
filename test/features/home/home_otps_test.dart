import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/authenticator/application/otps_controller.dart';
import 'package:keykey/features/authenticator/data/otp_content.dart';
import 'package:keykey/features/authenticator/data/otp_parameters.dart';
import 'package:keykey/features/authenticator/data/otp_repository.dart';
import 'package:keykey/features/home/presentation/home_otp_section.dart';
import 'package:keykey/features/vault/application/recent_records.dart';

import '../../support/fake_vault_service.dart';

OtpItem _otp(int id, String issuer, {bool trashed = false}) =>
    FakeOtpRepository.item(
      OtpContent(
        parameters: OtpParameters.totp(secret: utf8.encode('$issuer-anahtar')),
        issuer: issuer,
        trashedAt: trashed ? DateTime.utc(2026, 12) : null,
      ),
      id: id,
    );

List<String> _issuers(List<OtpItem> items) => [
  for (final item in items) item.content.issuer,
];

void main() {
  final state = OtpsLoaded(
    items: [
      _otp(1, 'Amazon'),
      _otp(2, 'Banka'),
      _otp(3, 'Cüzdan'),
      _otp(4, 'Discord'),
      _otp(5, 'Eski', trashed: true),
    ],
    unreadableCount: 0,
  );
  Uint8List id(int n) => state.items[n - 1].id;
  final t = DateTime.utc(2026, 12, 5);

  test('kullanım yoksa listenin sırasıyla ilk 3', () {
    expect(_issuers(homeOtps(state, RecentRecords.empty)), [
      'Amazon',
      'Banka',
      'Cüzdan',
    ]);
  });

  test('önce son kullanılanlar kullanım sırasıyla, sonra liste', () {
    final recents = RecentRecords.empty
        .touch(id(4), otp: true, at: t)
        .touch(id(2), otp: true, at: t.add(const Duration(minutes: 1)));
    expect(_issuers(homeOtps(state, recents)), ['Banka', 'Discord', 'Amazon']);
  });

  test('çöpteki ve silinmiş hesaplar yok, en çok 3', () {
    var recents = RecentRecords.empty
        .touch(id(5), otp: true, at: t)
        .touch(Uint8List(16)..[15] = 99, otp: true, at: t);
    for (final n in [1, 2, 3, 4]) {
      recents = recents.touch(id(n), otp: true, at: t);
    }
    final shown = homeOtps(state, recents);
    expect(shown, hasLength(3));
    expect(_issuers(shown), ['Discord', 'Cüzdan', 'Banka']);
  });
}
