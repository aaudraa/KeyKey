import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/application/recent_records.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';
import 'package:keykey/features/vault/data/recent_records_store.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

Uint8List _id(int n) => Uint8List.fromList(
  List.filled(16, 0)
    ..[14] = n ~/ 256
    ..[15] = n % 256,
);

void main() {
  late SodiumSumo sodium;
  late VaultDatabase database;
  late VaultStore store;
  late FakeVaultService service;
  late VaultSession session;

  setUpAll(() async => sodium = await SodiumSumoInit.init());

  setUp(() {
    database = VaultDatabase(NativeDatabase.memory());
    store = VaultStore(database);
    service = FakeVaultService(sodium);
    session = service.newSession();
  });

  tearDown(() => database.close());

  ProviderContainer open() {
    final container = ProviderContainer(
      overrides: [
        vaultServiceProvider.overrideWithValue(service),
        initialVaultStatusProvider.overrideWithValue(VaultOpen(session)),
        recentRecordsStoreFactoryProvider.overrideWithValue(
          (session) => RecentRecordsStore(
            store: store,
            session: session,
            sodium: sodium,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(recentRecordsProvider, (_, _) {});
    return container;
  }

  Future<RecentRecords> onDisk() =>
      RecentRecordsStore(store: store, session: session, sodium: sodium).load();

  test('kasa açılınca diskteki liste yüklenir', () async {
    final saved = RecentRecords.empty.touch(
      _id(9),
      otp: false,
      at: DateTime.utc(2026, 12, 4),
    );
    await RecentRecordsStore(
      store: store,
      session: session,
      sodium: sodium,
    ).save(saved);
    final container = open();
    await pumpEventQueue();
    expect(container.read(recentRecordsProvider), saved);
  });

  test('yüklenmeden önceki dokunuş kaybolmaz', () async {
    await RecentRecordsStore(
      store: store,
      session: session,
      sodium: sodium,
    ).save(
      RecentRecords.empty.touch(
        _id(9),
        otp: false,
        at: DateTime.utc(2026, 12, 4),
      ),
    );
    final container = open();
    container.read(recentRecordsProvider.notifier).touch(_id(1));
    await pumpEventQueue();
    final ids = [
      for (final use in container.read(recentRecordsProvider).vault) use.id[15],
    ];
    expect(ids, [1, 9]);
    expect(await onDisk(), container.read(recentRecordsProvider));
  });

  test('art arda 50 dokunuştan sonra disk bellekle aynı', () async {
    final container = open();
    await pumpEventQueue();
    final controller = container.read(recentRecordsProvider.notifier);
    for (var i = 0; i < 50; i++) {
      controller.touch(_id(i), otp: i.isOdd);
      expect(container.read(recentRecordsProvider).vault.isNotEmpty, isTrue);
    }
    await pumpEventQueue(times: 200);
    final memory = container.read(recentRecordsProvider);
    expect(memory.vault.first.id[15], 48);
    expect(memory.otps.first.id[15], 49);
    expect(await onDisk(), memory);
  });

  test('flush yazım bitince döner; hemen kilitlense de diskte', () async {
    final container = open();
    final controller = container.read(recentRecordsProvider.notifier)
      ..touch(_id(5));
    await controller.flush();
    // Kilit oturumu kapatır; disk aynı anahtarın kopyasıyla okunur.
    final copy = VaultSession(
      header: session.header,
      vaultKey: session.vaultKey.copy(),
      records: session.records,
    );
    addTearDown(copy.dispose);
    container.read(vaultControllerProvider.notifier).lock();
    final ids = [
      for (final use in (await RecentRecordsStore(
        store: store,
        session: copy,
        sodium: sodium,
      ).load()).vault)
        use.id[15],
    ];
    expect(ids, [5]);
  });

  test('kilitte bellekteki liste boşalır, açılınca geri gelir', () async {
    final container = open();
    await pumpEventQueue();
    container.read(recentRecordsProvider.notifier).touch(_id(3));
    await pumpEventQueue();
    container.read(vaultControllerProvider.notifier).lock();
    expect(container.read(recentRecordsProvider), RecentRecords.empty);
    // Kilitliyken dokunuş yok sayılır.
    container.read(recentRecordsProvider.notifier).touch(_id(4));
    expect(container.read(recentRecordsProvider), RecentRecords.empty);
  });
}
