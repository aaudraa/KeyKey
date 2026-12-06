import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/sync/data/sync_marks.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Senkronun bu cihazda açıldığı an ve neden durduğu: cihaz sırları.
/// Tasarım: resources/docs/senkron-durdurma.md, "Notun tazeliği" ve
/// "Durma bilgisi".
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

  SyncMarks marks([VaultSession? other]) =>
      SyncMarks(store: store, session: other ?? session, sodium: sodium);

  test('açılış anı yazılıp milisaniye hassasiyetiyle okunuyor', () async {
    final at = DateTime.utc(2026, 12, 5, 18, 30, 1, 234, 567);
    await marks().writeEnabledAt(at);
    final read = await marks().readEnabledAt();
    expect(
      read!.isAtSameMomentAs(DateTime.utc(2026, 12, 5, 18, 30, 1, 234)),
      isTrue,
    );
    expect(await store.readDeviceSecret(SyncMarks.enabledName), isNotNull);
  });

  test('satır yoksa açılış anı ve durma bilgisi yok', () async {
    expect(await marks().readEnabledAt(), isNull);
    expect(await marks().readStopped(), isNull);
  });

  test('başka kasanın oturumu okuyamıyor', () async {
    await marks().writeEnabledAt(DateTime.utc(2026, 12, 5));
    await marks().writeStopped(
      SyncStopped(by: 'a1b2c3', byName: 'Telefon', at: DateTime.utc(2026)),
    );
    final other = FakeVaultService(sodium).newSession();
    addTearDown(other.dispose);
    expect(await marks(other).readEnabledAt(), isNull);
    expect(await marks(other).readStopped(), isNull);
  });

  test('durma bilgisi yazılıp okunuyor ve siliniyor', () async {
    final at = DateTime.utc(2026, 12, 5, 9, 15);
    await marks().writeStopped(
      SyncStopped(by: 'a1b2c3', byName: 'Telefon', at: at),
    );
    final read = (await marks().readStopped())!;
    expect(read.by, 'a1b2c3');
    expect(read.byName, 'Telefon');
    expect(read.at.isAtSameMomentAs(at), isTrue);

    await marks().writeStopped(SyncStopped(by: 'b2c3d4', at: at));
    expect((await marks().readStopped())!.byName, isNull);

    await marks().clearStopped();
    expect(await marks().readStopped(), isNull);
    expect(await store.readDeviceSecret(SyncMarks.stoppedName), isNull);
  });

  test('bozuk durma bilgisi yok sayılıyor', () async {
    await marks().writeEnabledAt(DateTime.utc(2026));
    // Açılış anının şifreli verisi başka adla çözülemez.
    final blob = await store.readDeviceSecret(SyncMarks.enabledName);
    await store.writeDeviceSecret(SyncMarks.stoppedName, blob!);
    expect(await marks().readStopped(), isNull);
  });
}
