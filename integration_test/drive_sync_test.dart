import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keykey/core/backup/backup_codec.dart';
import 'package:keykey/core/network/drive_client.dart';
import 'package:keykey/core/network/sync_transport.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_service.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/sync/application/sync_service.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sodium/sodium_sumo.dart';

import '../test/core/network/fake_drive_server.dart';

/// Telefonda, bu cihazın kendi adresinde çalışan sahte Drive sunucusuyla
/// gerçek Drive istemcisi, gerçek SQLite ve libsodium: iki telefonun
/// kasası Drive taşıyıcısıyla birleşiyor.
final class _Phone {
  new(this.database, this.store, this.session, this.service, this.settings);

  final VaultDatabase database;
  final VaultStore store;
  final VaultSession session;
  final SyncService service;
  SyncSettings settings;
  final cache = SyncCache();

  Future<SyncResult> sync() async {
    final result = await service.sync(session, settings, cache: cache);
    settings = settings.withLastSync(result.at, result.digest);
    return result;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late SodiumSumo sodium;
  late FakeDriveServer drive;
  late Directory directory;
  final phones = <_Phone>[];

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() async {
    drive = FakeDriveServer();
    await drive.start();
    final support = await getApplicationSupportDirectory();
    directory = support.createTempSync('drive_testi_');
  });

  tearDown(() async {
    for (final phone in phones) {
      phone.session.dispose();
      await phone.database.close();
    }
    phones.clear();
    await drive.stop();
    directory.deleteSync(recursive: true);
  });

  Uint8List id(int n) => Uint8List(16)..[15] = n;

  _Phone phone(
    String device,
    VaultDatabase database,
    VaultStore store,
    VaultSession session,
  ) {
    final result = _Phone(
      database,
      store,
      session,
      SyncService(
        store: store,
        codec: BackupCodec(sodium),
        sodium: sodium,
        transport: (settings) => DriveClient(
          account: (settings as DriveSyncSettings).account,
          token: ({required renew}) async => 'izin-1',
          apiBase: drive.apiBase,
          uploadBase: drive.uploadBase,
        ),
        device: device,
        deviceName: () async => 'Telefon $device',
        now: () => DateTime.now().toUtc(),
      ),
      DriveSyncSettings(account: 'furkan@gmail.com'),
    );
    phones.add(result);
    return result;
  }

  Future<_Phone> first(String device) async {
    final database = VaultDatabase.openFile(
      File('${directory.path}/$device.db'),
    );
    final store = VaultStore(database);
    final vaults = VaultService(sodium: sodium, store: store);
    final pending = await vaults.prepareVault('Ana-Parola-2026');
    final session = await vaults.confirmRecoveryKey(
      pending,
      pending.recoveryKeyText,
    );
    return phone(device, database, store, session);
  }

  Future<_Phone> second(_Phone other, String device) async {
    final database = VaultDatabase.openFile(
      File('${directory.path}/$device.db'),
    );
    final store = VaultStore(database);
    await store.createVault(other.session.header);
    final session = VaultService(sodium: sodium, store: store)
        .openRestoredSession(
          other.session.header,
          sodium.secureCopy(other.session.vaultKey.extractBytes()),
        );
    return phone(device, database, store, session);
  }

  Future<void> addLogin(_Phone phone, int n) {
    final now = DateTime.now().toUtc();
    return phone.store.putRecord(
      StoredRecord(
        id: id(n),
        type: 'login',
        blob: phone.session.records.encrypt(
          recordId: id(n),
          type: 'login',
          plainText: LoginContent(name: 'Site $n').toJsonBytes(),
        ),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<List<int>> loginIds(_Phone phone) async => [
    for (final r in await phone.store.allRecords())
      if (r.type == 'login') r.id[15],
  ]..sort();

  List<String> names() =>
      [for (final file in drive.files.values) file.name]..sort();

  test('iki telefonun kayıtları Drive üzerinden birleşiyor', () async {
    final a = await first('a1b2c3');
    await addLogin(a, 1);
    expect((await a.sync()).uploaded, isTrue);
    expect(names(), ['keykey-sync-a1b2c3.keykey']);

    final b = await second(a, 'b2c3d4');
    await addLogin(b, 2);
    await b.sync();
    expect(await loginIds(b), [1, 2]);

    await a.sync();
    expect(await loginIds(a), [1, 2]);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    await b.store.deleteRecord(id(1));
    await b.sync();
    await a.sync();
    expect(await loginIds(a), [2]);

    await b.sync();
    expect(await loginIds(b), [2]);
    expect(names(), ['keykey-sync-a1b2c3.keykey', 'keykey-sync-b2c3d4.keykey']);
    // Her yazmadan sonra eski sürümler silindi.
    for (final file in drive.files.values) {
      expect(file.revisions, hasLength(1), reason: file.name);
    }
  });

  test('klasördeki yabancı dosya eşitlemeyi bozmuyor', () async {
    final a = await first('a1b2c3');
    await addLogin(a, 1);
    await a.sync();
    drive.put('keykey-sync-deneme.keykey', [1, 2, 3, 4]);
    final b = await second(a, 'b2c3d4');

    final result = await b.sync();

    expect(await loginIds(b), [1]);
    expect([for (final d in result.devices) d.device]..sort(), [
      'a1b2c3',
      'b2c3d4',
    ]);
  });

  test('başka hesabın izni hiçbir şey okumadan duruyor', () async {
    final a = await first('a1b2c3');
    await addLogin(a, 1);
    drive.email = 'baska@gmail.com';
    await expectLater(
      a.sync(),
      throwsA(
        isA<SyncTransportException>().having(
          (e) => e.kind,
          'kind',
          SyncFailureKind.accountMismatch,
        ),
      ),
    );
    expect(drive.files, isEmpty);
  });
}
