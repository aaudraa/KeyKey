import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/vault/application/recent_records.dart';
import 'package:keykey/features/vault/data/recent_records_store.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

Uint8List _id(int n) => Uint8List.fromList(List.filled(16, 0xab)..[15] = n);

void main() {
  late SodiumSumo sodium;
  late VaultDatabase database;
  late VaultStore store;
  late VaultSession session;

  setUpAll(() async => sodium = await SodiumSumoInit.init());

  setUp(() {
    database = VaultDatabase(NativeDatabase.memory());
    store = VaultStore(database);
    session = FakeVaultService(sodium).newSession();
  });

  tearDown(() async {
    session.dispose();
    await database.close();
  });

  RecentRecordsStore storeFor(VaultSession session) =>
      RecentRecordsStore(store: store, session: session, sodium: sodium);

  final recents = RecentRecords.empty
      .touch(_id(1), otp: false, at: DateTime.utc(2026, 12, 5))
      .touch(_id(2), otp: true, at: DateTime.utc(2026, 12, 5, 1));

  test('yazılan geri okunur', () async {
    await storeFor(session).save(recents);
    expect(await storeFor(session).load(), recents);
  });

  test('satır yoksa boş', () async {
    expect(await storeFor(session).load(), RecentRecords.empty);
  });

  test('diskteki satırda kimlik düz metin değil', () async {
    await storeFor(session).save(recents);
    final blob = await store.readDeviceSecret(RecentRecordsStore.secretName);
    expect(blob, isNotNull);
    final text = latin1.decode(blob!);
    expect(text, isNot(contains('abababab')));
    expect(text, isNot(contains('vault')));
    // Ham kimlik baytları da yok.
    expect(
      String.fromCharCodes(blob),
      isNot(contains(String.fromCharCodes(_id(1)))),
    );
  });

  test('başka kasanın anahtarıyla çözülmez, boş döner', () async {
    await storeFor(session).save(recents);
    final other = FakeVaultService(sodium).newSession();
    addTearDown(other.dispose);
    // Aynı kasa kimliği, başka anahtar ya da başka kimlik: ikisi de boş.
    expect(await storeFor(other).load(), RecentRecords.empty);
  });

  test('kasa değiştirilince (replaceVault) satır yok', () async {
    await storeFor(session).save(recents);
    await store.deleteAllDeviceSecrets();
    expect(await store.readDeviceSecret(RecentRecordsStore.secretName), isNull);
    expect(await storeFor(session).load(), RecentRecords.empty);
  });
}
