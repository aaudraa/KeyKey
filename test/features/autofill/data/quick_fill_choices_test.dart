import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/autofill/data/quick_fill_choices.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../../support/fake_vault_service.dart';

Uint8List id(int n) => Uint8List.fromList([n, n + 1]);

void main() {
  late SodiumSumo sodium;
  late VaultStore store;
  late VaultSession session;
  late QuickFillChoices choices;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    final database = VaultDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    store = VaultStore(database);
    session = FakeVaultService(sodium).newSession();
    choices = QuickFillChoices(store, sodium);
  });

  test('hatırlanan seçim geri okunur', () async {
    expect(await choices.lastFor(session, 'steam.exe'), isNull);
    await choices.remember(session, 'steam.exe', id(1));
    await choices.remember(session, 'discord.exe', id(5));
    expect(await choices.lastFor(session, 'steam.exe'), id(1));
    await choices.remember(session, 'steam.exe', id(3));
    expect(await choices.lastFor(session, 'steam.exe'), id(3));
    expect(await choices.lastFor(session, 'discord.exe'), id(5));
  });

  test('depo şifreli: düz metinde anahtar görünmez', () async {
    await choices.remember(session, 'gizli-program.exe', id(1));
    final blob = await store.readDeviceSecret(QuickFillChoices.secretName);
    expect(blob, isNotNull);
    expect(String.fromCharCodes(blob!).contains('gizli-program'), isFalse);
  });

  test('201. anahtarda en eski girdi düşer', () async {
    for (var i = 0; i <= QuickFillChoices.maxEntries; i++) {
      await choices.remember(session, 'p$i.exe', id(i % 200));
    }
    expect(await choices.lastFor(session, 'p0.exe'), isNull);
    expect(await choices.lastFor(session, 'p1.exe'), isNotNull);
    expect(
      await choices.lastFor(session, 'p${QuickFillChoices.maxEntries}.exe'),
      isNotNull,
    );
  });

  test('forgetLogin o kaydın bütün girdilerini siler', () async {
    await choices.remember(session, 'a.exe', id(1));
    await choices.remember(session, 'b.exe', id(1));
    await choices.remember(session, 'c.exe', id(2));
    await choices.forgetLogin(session, id(1));
    expect(await choices.lastFor(session, 'a.exe'), isNull);
    expect(await choices.lastFor(session, 'b.exe'), isNull);
    expect(await choices.lastFor(session, 'c.exe'), id(2));
  });

  test('başka kasanın anahtarıyla okunan depo boş sayılır', () async {
    await choices.remember(session, 'a.exe', id(1));
    final other = FakeVaultService(sodium).newSession();
    expect(await choices.lastFor(other, 'a.exe'), isNull);
    await choices.remember(other, 'b.exe', id(2));
    expect(await choices.lastFor(other, 'b.exe'), id(2));
  });
}
