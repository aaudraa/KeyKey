import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:keykey/core/storage/storage_exceptions.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

part 'vault_database.g.dart';

/// Kasa üst bilgisinin durduğu tek satırlık tablo.
///
/// Bu satırın varlığı, kasanın kurulu olduğunu gösteren tek işarettir.
@DataClassName('VaultMetaRow')
class VaultMeta extends Table {
  IntColumn get id => integer().customConstraint('NOT NULL CHECK (id = 1)')();
  TextColumn get header => text()();

  /// Parola yuvasının son değiştiği an (şema 2). Senkron, öteki telefonlara
  /// hangi yuvanın daha yeni olduğunu buna bakarak söyler.
  IntColumn get passwordChangedAt => integer().nullable()();

  /// Kurtarma yuvasının son değiştiği an (şema 2).
  IntColumn get recoveryChangedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Şifreli kayıtlar. Başlık, kullanıcı adı ve URL `blob` alanının içindedir.
@DataClassName('RecordRow')
class Records extends Table {
  BlobColumn get id =>
      blob().customConstraint('NOT NULL CHECK (length(id) = 16)')();
  TextColumn get type => text()();
  BlobColumn get payload => blob().named('blob')();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  bool get withoutRowId => true;
}

/// Kalıcı silinen kayıtların izi (şema 2): kimlik ve silinme anı. Senkronda
/// başka telefonun dosyası silinen kaydı geri getirmesin diye tutulur.
@DataClassName('TombstoneRow')
class Tombstones extends Table {
  BlobColumn get id =>
      blob().customConstraint('NOT NULL CHECK (length(id) = 16)')();
  IntColumn get deletedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  bool get withoutRowId => true;
}

/// Parmak izi yuvası. Yalnızca özellik açıksa satır vardır, yedeğe girmez.
@DataClassName('BiometricSlotRow')
class BiometricSlot extends Table {
  IntColumn get id => integer().customConstraint('NOT NULL CHECK (id = 1)')();
  BlobColumn get iv =>
      blob().customConstraint('NOT NULL CHECK (length(iv) = 12)')();
  BlobColumn get cipherText =>
      blob().customConstraint('NOT NULL CHECK (length(cipher_text) = 48)')();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Yalnızca bu cihazda duran şifreli sırlar (ör. masaüstündeki Drive
/// yenileme belirteci). Kasa anahtarından türetilen ayrı anahtarla şifreli
/// (`DeviceSecretCipher`); yedeğe ve senkron dosyasına girmez.
@DataClassName('DeviceSecretRow')
class DeviceSecrets extends Table {
  TextColumn get name => text().customConstraint(
    'NOT NULL CHECK (length(name) BETWEEN 1 AND 64)',
  )();
  BlobColumn get payload => blob().named('blob')();

  @override
  Set<Column<Object>> get primaryKey => {name};
}

/// Hatalı parola denemeleri. Uygulama yeniden başlayınca sıfırlanmaz.
@DataClassName('UnlockStateRow')
class UnlockState extends Table {
  IntColumn get id => integer().customConstraint('NOT NULL CHECK (id = 1)')();
  IntColumn get failedAttempts => integer()();
  IntColumn get lastFailedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Eski sarmalama satırlarının dosyanın boş alanında kalmamasını sağlar.
///
/// Ayrıntılar güvenlik tasarımı belgesinin Depolama bölümünde.
void configureConnection(sqlite.Database database) {
  database
    ..execute('PRAGMA journal_mode = DELETE')
    // Doldurma ekranı aynı dosyayı ikinci bir bağlantıyla açabilir; aynı anda
    // yazmada hemen hata vermek yerine beş saniye beklenir.
    ..execute('PRAGMA busy_timeout = 5000')
    ..execute('PRAGMA secure_delete = ON');
}

@DriftDatabase(
  tables: [
    VaultMeta,
    Records,
    BiometricSlot,
    UnlockState,
    Tombstones,
    DeviceSecrets,
  ],
)
final class VaultDatabase extends _$VaultDatabase {
  new(super.e);

  /// Verilen dosyayı arka planda çalışan bir bağlantıyla açar.
  ///
  /// Dosya daha yeni bir şemadaysa [UnsupportedSchemaException] fırlatır. Bu
  /// kontrol bağlantıdan önce yapılır, çünkü arka plandaki bağlantının hataları
  /// türünü kaybederek gelir.
  factory openFile(File file) {
    _rejectNewerSchema(file);
    return VaultDatabase(
      NativeDatabase.createInBackground(file, setup: configureConnection),
    );
  }

  /// Üst bilgi biçiminin sürümünden bağımsızdır.
  static const currentSchemaVersion = 3;

  @override
  int get schemaVersion => currentSchemaVersion;

  static void _rejectNewerSchema(File file) {
    if (!file.existsSync()) return;
    // Okuma-yazma açılır: yazma ortasında ölen bir süreç sıcak bir günlük
    // bırakmışsa SQLite onu ilk okumada geri alır. Salt okunur bağlantı geri
    // alamaz ve her açılışta hata verirdi. Sürüm okumak dosyaya yazmaz.
    final database = sqlite.sqlite3.open(
      file.path,
      mode: sqlite.OpenMode.readWrite,
    );
    try {
      final found = _readUserVersion(database);
      if (found > currentSchemaVersion) {
        throw UnsupportedSchemaException(from: found, to: currentSchemaVersion);
      }
    } finally {
      database.close();
    }
  }

  /// Öteki motor (ana uygulama ya da doldurma ekranı) o an yazıyorsa hemen
  /// düşmek yerine en çok bağlantı ayarındaki kadar (5 sn) bekler.
  ///
  /// Bekleme SQLite'ın `busy_timeout`una bırakılmaz: Dart VM'in sinyalleri
  /// (hata ayıklama ve test modunda) SQLite'ın uykusunu kesiyor, 5 saniyelik
  /// bekleme Linux'ta 65 ms'de bitiyordu. Dart'ın `sleep`i kesilince kalan
  /// süreyi tamamlar.
  static int _readUserVersion(sqlite.Database database) {
    const busy = 5; // SQLITE_BUSY
    final waited = Stopwatch()..start();
    while (true) {
      try {
        return database.userVersion;
      } on sqlite.SqliteException catch (error) {
        if (error.resultCode != busy || waited.elapsed >= _busyLimit) rethrow;
        sleep(const Duration(milliseconds: 50));
      }
    }
  }

  Future<Set<String>> _columnsOf(String table) async {
    final rows = await customSelect('PRAGMA table_info("$table")').get();
    return {for (final row in rows) row.read<String>('name')};
  }

  static const _busyLimit = Duration(seconds: 5);

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    // Yalnızca bilinen göçler. Daha yeni bir sürümün yazdığı dosya da buraya
    // düşer ve açılmaz, çünkü eski kod bilmediği bir şemayı bozabilir.
    onUpgrade: (migrator, from, to) async {
      if (from < 1 || to != currentSchemaVersion || from >= to) {
        throw UnsupportedSchemaException(from: from, to: to);
      }
      // Tek işlemde ve tekrar çalıştırılabilir: drift göçü işleme sarmıyor,
      // sürümü sonra ayrıca yazıyor. Eski sürümler arada ölünce sütunu
      // eklenmiş ama sürümü eski bir dosya bırakmış olabilir.
      await transaction(() async {
        if (from < 2) {
          await migrator.createTable(tombstones);
          final existing = await _columnsOf(vaultMeta.actualTableName);
          for (final column in [
            vaultMeta.passwordChangedAt,
            vaultMeta.recoveryChangedAt,
          ]) {
            if (!existing.contains(column.name)) {
              await migrator.addColumn(vaultMeta, column);
            }
          }
        }
        if (from < 3) await migrator.createTable(deviceSecrets);
      });
    },
  );
}
