import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/crypto/device_secret_cipher.dart';
import 'package:sodium/sodium_sumo.dart';

/// Cihaza özel sırlar (ör. Drive yenileme belirteci) kasa anahtarından
/// türetilen ayrı bir anahtarla şifrelenir. Tasarım: resources/docs/windows.md,
/// "Google Drive (masaüstü)".
void main() {
  late SodiumSumo sodium;
  late SecureKey vaultKey;
  final vaultId = Uint8List.fromList(List.filled(16, 7));

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() => vaultKey = sodium.secureRandom(32));
  tearDown(() => vaultKey.dispose());

  Uint8List text(String value) => Uint8List.fromList(utf8.encode(value));

  test('şifrelenen sır geri çözülüyor', () {
    final cipher = DeviceSecretCipher(sodium, vaultKey, vaultId);
    addTearDown(cipher.dispose);
    final blob = cipher.encrypt('driveRefreshToken', text('1//belirtec'));
    expect(blob[0], 1);
    expect(
      utf8.decode(cipher.decrypt('driveRefreshToken', blob)!),
      '1//belirtec',
    );
  });

  test('başka adla çözülemiyor', () {
    final cipher = DeviceSecretCipher(sodium, vaultKey, vaultId);
    addTearDown(cipher.dispose);
    final blob = cipher.encrypt('driveRefreshToken', text('x'));
    expect(cipher.decrypt('baska', blob), isNull);
  });

  test('başka kasa kimliğiyle çözülemiyor', () {
    final cipher = DeviceSecretCipher(sodium, vaultKey, vaultId);
    addTearDown(cipher.dispose);
    final other = DeviceSecretCipher(
      sodium,
      vaultKey,
      Uint8List.fromList(List.filled(16, 8)),
    );
    addTearDown(other.dispose);
    final blob = cipher.encrypt('driveRefreshToken', text('x'));
    expect(other.decrypt('driveRefreshToken', blob), isNull);
  });

  test('bozuk ya da kısa veri çözülemiyor', () {
    final cipher = DeviceSecretCipher(sodium, vaultKey, vaultId);
    addTearDown(cipher.dispose);
    final blob = cipher.encrypt('driveRefreshToken', text('x'));
    final tampered = Uint8List.fromList(blob)..[blob.length - 1] ^= 1;
    expect(cipher.decrypt('driveRefreshToken', tampered), isNull);
    expect(cipher.decrypt('driveRefreshToken', Uint8List(5)), isNull);
    final wrongVersion = Uint8List.fromList(blob)..[0] = 2;
    expect(cipher.decrypt('driveRefreshToken', wrongVersion), isNull);
  });

  test('kayıtların anahtarıyla şifrelenmiş veriden ayrı bir anahtar', () {
    // Aynı kasa anahtarından türetilen başka bağlamlar bu veriyi açamaz:
    // sır kendi HKDF bağlamıyla şifrelenir.
    expect(DeviceSecretCipher.context, 'keykey/v1/device-secrets');
  });
}
