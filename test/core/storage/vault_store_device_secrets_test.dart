import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';

import 'test_data.dart';

/// Cihaza özel şifreli sırlar (`device_secrets`). Yedeğe ve senkron
/// dosyasına girmez; kasa değişince silinir.
void main() {
  late VaultDatabase database;
  late VaultStore store;

  setUp(() {
    database = VaultDatabase(NativeDatabase.memory());
    store = VaultStore(database);
  });

  tearDown(() => database.close());

  Uint8List bytes(int fill) => Uint8List.fromList(List.filled(40, fill));

  test('yazılan sır okunuyor, üzerine yazılıyor ve siliniyor', () async {
    const name = VaultStore.driveRefreshToken;
    expect(await store.readDeviceSecret(name), isNull);

    await store.writeDeviceSecret(name, bytes(1));
    expect(await store.readDeviceSecret(name), bytes(1));

    await store.writeDeviceSecret(name, bytes(2));
    expect(await store.readDeviceSecret(name), bytes(2));

    await store.deleteDeviceSecret(name);
    expect(await store.readDeviceSecret(name), isNull);
  });

  test('hepsi birden siliniyor', () async {
    await store.writeDeviceSecret('a', bytes(1));
    await store.writeDeviceSecret('b', bytes(2));
    await store.deleteAllDeviceSecrets();
    expect(await store.readDeviceSecret('a'), isNull);
    expect(await store.readDeviceSecret('b'), isNull);
  });

  test(
    'kasa değiştirilince (geri yükleme, katılma) sırlar siliniyor',
    () async {
      await store.createVault(sampleHeader());
      await store.writeDeviceSecret(VaultStore.driveRefreshToken, bytes(1));

      await store.replaceVault(sampleHeader(fill: 2), const []);

      expect(
        await store.readDeviceSecret(VaultStore.driveRefreshToken),
        isNull,
      );
    },
  );
}
