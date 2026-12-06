import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/crypto/associated_data.dart';
import 'package:keykey/core/crypto/device_secret_cipher.dart';
import 'package:keykey/features/sync/data/sync_stop_note.dart';
import 'package:sodium/sodium_sumo.dart';

/// Senkronu öteki cihazlarda durduran şifreli not. Tasarım:
/// resources/docs/senkron-durdurma.md, "Not dosyaları".
void main() {
  late SodiumSumo sodium;
  late SecureKey vaultKey;
  final vaultId = Uint8List.fromList(List.filled(16, 7));
  const file = 'keykey-dur-b2c3d4.keykey';

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() => vaultKey = sodium.secureRandom(32));
  tearDown(() => vaultKey.dispose());

  SyncStopNoteCipher cipher({Uint8List? id}) {
    final value = SyncStopNoteCipher(sodium, vaultKey, id ?? vaultId);
    addTearDown(value.dispose);
    return value;
  }

  final note = SyncStopNote(
    by: 'a1b2c3',
    byName: 'Telefon',
    at: DateTime.fromMillisecondsSinceEpoch(1764950000000),
    wipe: true,
    targets: {'b2c3d4': DateTime.fromMillisecondsSinceEpoch(1764940000000)},
  );

  /// Tasarımdaki anahtar ve AD ile, kodu kullanmadan mühürler.
  Uint8List rawSeal(String name, String json, {int version = 1}) {
    final key = sodium.crypto.kdfHkdfSha256.expand(
      masterKey: vaultKey,
      context: 'keykey/v1/sync-stop',
      outLen: 32,
    );
    addTearDown(key.dispose);
    final aead = sodium.crypto.aeadXChaCha20Poly1305IETF;
    final nonce = sodium.randombytes.buf(aead.nonceBytes);
    final cipherText = aead.encrypt(
      message: Uint8List.fromList(utf8.encode(json)),
      nonce: nonce,
      key: key,
      additionalData: buildAssociatedData([
        'keykey/v1/sync-stop',
        vaultId,
        name,
      ]),
    );
    return Uint8List.fromList([version, ...nonce, ...cipherText]);
  }

  test('dosya adları', () {
    expect(SyncStopNote.fileNameFor('a1b2c3'), 'keykey-dur-a1b2c3.keykey');
    expect(SyncStopNote.allFileName, 'keykey-dur-hepsi.keykey');
    expect(SyncStopNote.deviceFile.firstMatch(file)?.group(1), 'b2c3d4');
    expect(
      SyncStopNote.deviceFile.hasMatch('keykey-dur-hepsi.keykey'),
      isFalse,
    );
    expect(() => SyncStopNote.fileNameFor('XYZ'), throwsArgumentError);
  });

  test('mühürlenen not bütün alanlarıyla açılıyor', () {
    final blob = cipher().seal(file, note);
    expect(blob[0], 1);
    final opened = cipher().open(file, blob)!;
    expect(opened.by, 'a1b2c3');
    expect(opened.byName, 'Telefon');
    expect(opened.at, note.at);
    expect(opened.wipe, isTrue);
    expect(opened.targets, note.targets);
  });

  test('adı olmayan not', () {
    final plain = SyncStopNote(
      by: 'a1b2c3',
      at: note.at,
      wipe: false,
      targets: const {},
    );
    final opened = cipher().open(file, cipher().seal(file, plain))!;
    expect(opened.byName, isNull);
    expect(opened.wipe, isFalse);
    expect(opened.targets, isEmpty);
  });

  test('tasarımdaki anahtar ve AD ile mühürlenen not açılıyor', () {
    final blob = rawSeal(
      file,
      '{"v":1,"by":"a1b2c3","byName":null,"at":5,"wipe":false,'
      '"targets":{"b2c3d4":4}}',
    );
    final opened = cipher().open(file, blob)!;
    expect(opened.at, DateTime.fromMillisecondsSinceEpoch(5));
    expect(opened.targets, {'b2c3d4': DateTime.fromMillisecondsSinceEpoch(4)});
  });

  test('başka kasa kimliğiyle açılmıyor', () {
    final blob = cipher().seal(file, note);
    expect(
      cipher(id: Uint8List.fromList(List.filled(16, 8))).open(file, blob),
      isNull,
    );
  });

  test('başka dosya adıyla açılmıyor', () {
    final blob = cipher().seal(file, note);
    expect(cipher().open('keykey-dur-hepsi.keykey', blob), isNull);
  });

  test('cihaz sırrı anahtarıyla şifrelenmiş veri açılmıyor', () {
    final secrets = DeviceSecretCipher(sodium, vaultKey, vaultId);
    addTearDown(secrets.dispose);
    final blob = secrets.encrypt(
      file,
      Uint8List.fromList(utf8.encode('{"v":1}')),
    );
    expect(cipher().open(file, blob), isNull);
  });

  test('bozuk, kısa ya da bilinmeyen sürümlü veri açılmıyor', () {
    final blob = cipher().seal(file, note);
    expect(
      cipher().open(file, Uint8List.fromList(blob)..[blob.length - 1] ^= 1),
      isNull,
    );
    expect(cipher().open(file, Uint8List(10)), isNull);
    expect(cipher().open(file, Uint8List.fromList(blob)..[0] = 2), isNull);
  });

  group('geçersiz içerik', () {
    for (final (name, json) in [
      ('JSON değil', 'dur'),
      ('sürüm 2', '{"v":2,"by":"a1b2c3","at":1,"wipe":false,"targets":{}}'),
      ('by deseni', '{"v":1,"by":"XYZ","at":1,"wipe":false,"targets":{}}'),
      (
        'hedef deseni',
        '{"v":1,"by":"a1b2c3","at":1,"wipe":false,"targets":{"XYZ":1}}',
      ),
      (
        'hedef zamanı sayı değil',
        '{"v":1,"by":"a1b2c3","at":1,"wipe":false,"targets":{"b2c3d4":"x"}}',
      ),
      // DateTime ±8.64e15 ms dışını taşımaz; RangeError eşitlemeyi düşürürdü.
      (
        'zaman aralık dışı',
        '{"v":1,"by":"a1b2c3","at":9000000000000000,"wipe":false,'
            '"targets":{}}',
      ),
      (
        'hedef zamanı aralık dışı',
        '{"v":1,"by":"a1b2c3","at":1,"wipe":false,'
            '"targets":{"b2c3d4":-9000000000000000}}',
      ),
      ('wipe yok', '{"v":1,"by":"a1b2c3","at":1,"targets":{}}'),
      (
        'byName sayı',
        '{"v":1,"by":"a1b2c3","byName":3,"at":1,"wipe":false,"targets":{}}',
      ),
    ]) {
      test(
        name,
        () => expect(cipher().open(file, rawSeal(file, json)), isNull),
      );
    }
    test('sürüm baytı 2 olan doğru şifreli veri', () {
      final blob = rawSeal(
        file,
        '{"v":1,"by":"a1b2c3","at":1,"wipe":false,"targets":{}}',
        version: 2,
      );
      expect(cipher().open(file, blob), isNull);
    });
  });
}
