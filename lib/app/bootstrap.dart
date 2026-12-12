import 'dart:io';

import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/misc.dart';
import 'package:keykey/app/platform_services.dart';
import 'package:keykey/core/backup/backup_codec.dart';
import 'package:keykey/core/crypto/crypto_exceptions.dart';
import 'package:keykey/core/platform/app_packages.dart';
import 'package:keykey/core/platform/backup_folders.dart';
import 'package:keykey/core/platform/browser_link.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/desktop_settings.dart';
import 'package:keykey/core/platform/document_files.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/core/platform/export_file_picker.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/qr_image_reader.dart';
import 'package:keykey/core/platform/sensitive_clipboard.dart';
import 'package:keykey/core/platform/web_links.dart';
import 'package:keykey/core/platform/window_events.dart';
import 'package:keykey/core/platform/window_frame.dart';
import 'package:keykey/core/storage/storage_exceptions.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_service.dart';
import 'package:keykey/features/authenticator/application/otps_controller.dart';
import 'package:keykey/features/authenticator/data/import/platform_aes_gcm.dart';
import 'package:keykey/features/authenticator/data/otp_repository.dart';
import 'package:keykey/features/autofill/data/locked_site_index.dart';
import 'package:keykey/features/autofill/data/never_save_sites.dart';
import 'package:keykey/features/autofill/data/quick_fill_choices.dart';
import 'package:keykey/features/backup/application/auto_backup_controller.dart';
import 'package:keykey/features/backup/application/backup_service.dart';
import 'package:keykey/features/backup/application/restore_service.dart';
import 'package:keykey/features/backup/data/auto_backup_device.dart';
import 'package:keykey/features/backup/data/import/kdbx/platform_kdbx_kdf.dart';
import 'package:keykey/features/generator/data/wordlists.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/onboarding/application/remote_wipe_notice_controller.dart';
import 'package:keykey/features/onboarding/application/terms_controller.dart';
import 'package:keykey/features/onboarding/data/remote_wipe_notice.dart';
import 'package:keykey/features/onboarding/data/terms_acceptance.dart';
import 'package:keykey/features/settings/application/settings_controller.dart';
import 'package:keykey/features/settings/application/theme_controller.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/settings/data/theme_preference.dart';
import 'package:keykey/features/sync/application/sync_controller.dart';
import 'package:keykey/features/sync/application/sync_service.dart';
import 'package:keykey/features/sync/application/sync_transports.dart';
import 'package:keykey/features/sync/data/sync_marks.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';
import 'package:keykey/features/vault/application/records_controller.dart';
import 'package:keykey/features/vault/application/vault_transaction.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:keykey/features/vault/data/recent_records_store.dart';
import 'package:keykey/features/vault/data/vault_record_repository.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sodium/sodium_sumo.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Uygulamayı başlatır: libsodium'u yükler, kasa dosyasını açar ve başlangıç
/// durumunu belirler.
///
/// Dosya okunamıyorsa kullanıcıya hata ekranı gösterilir ve dosyaya dokunulmaz.
Future<List<Override>> bootstrap() async {
  final sodium = await SodiumSumoInit.init();
  final directory = await getApplicationSupportDirectory();
  final platform = currentPlatformServices();

  // Tema kasadan bağımsız: kasa dosyası açılamasa da seçilen temayla açılır.
  final themeStore = FileThemePreferenceStore(File('${directory.path}/theme'));
  final theme = [
    themePreferenceStoreProvider.overrideWithValue(themeStore),
    initialThemeModeProvider.overrideWithValue(await themeStore.read()),
  ];

  // Kullanım koşullarının kabulü de kasadan bağımsız: kasa kurulmadan ve
  // kilit açılmadan önce sorulur.
  final termsStore = FileTermsAcceptanceStore(File('${directory.path}/terms'));
  // Başka cihazdan silinen kasanın bilgisi de kasa dışında: kasa yok.
  final wipeStore = FileRemoteWipeNoticeStore(
    File('${directory.path}/uzaktan-silindi'),
  );
  final terms = [
    termsAcceptanceStoreProvider.overrideWithValue(termsStore),
    initialTermsAcceptedProvider.overrideWithValue(await termsStore.accepted()),
    remoteWipeNoticeStoreProvider.overrideWithValue(wipeStore),
    initialRemoteWipeNoticeProvider.overrideWithValue(await wipeStore.read()),
  ];

  // Bozuk dosyada kalıcı, öteki hatalarda (meşgul, dolu disk, salt okunur)
  // geçici hata ekranı: yakalanmazsa `runApp` hiç çağrılmaz, uygulama
  // açılış ekranında mesajsız kalırdı.
  final VaultDatabase? database;
  try {
    database = openVaultDatabase(File('${directory.path}/keykey.db'));
  } on Exception {
    return [
      ...theme,
      ...terms,
      initialVaultStatusProvider.overrideWithValue(
        const VaultUnavailable(transient: true),
      ),
    ];
  }
  if (database == null) {
    return [
      ...theme,
      ...terms,
      initialVaultStatusProvider.overrideWithValue(const VaultUnavailable()),
    ];
  }

  // Otomatik yedek dosyalarının adındaki cihaz kimliği: kasanın dışında,
  // yedekle taşınmaz; aynı klasörü kullanan iki kurulumu ayırır.
  final autoBackupDevice = await readOrCreateAutoBackupDevice(
    File('${directory.path}/auto_backup_device'),
    random: sodium.randombytes.buf,
  );

  final store = VaultStore(database);
  final desktop = platform.desktop;
  final service = VaultService(
    sodium: sodium,
    store: store,
    biometric: platform.biometric,
  );
  return [
    ...theme,
    ...terms,
    platformCapabilitiesProvider.overrideWithValue(
      desktop != null && await desktop.api.isPackaged()
          ? platform.capabilities.packaged()
          : platform.capabilities,
    ),
    randomSourceProvider.overrideWithValue(SodiumRandomSource(sodium)),
    sensitiveClipboardProvider.overrideWithValue(platform.clipboard),
    qrImageReaderProvider.overrideWithValue(platform.qrImages),
    exportFilePickerProvider.overrideWithValue(platform.exportFiles),
    documentFilesProvider.overrideWithValue(platform.documents),
    backupFoldersProvider.overrideWithValue(platform.folders),
    // Masaüstünde Drive izni açık kasanın anahtarıyla saklanır.
    driveAuthProvider.overrideWith(
      (ref) => platform.driveAuth(
        store: store,
        sodium: sodium,
        session: () => switch (ref.read(vaultControllerProvider)) {
          VaultOpen(:final session) => session,
          _ => null,
        },
      ),
    ),
    autoBackupDeviceProvider.overrideWithValue(autoBackupDevice),
    appPackagesProvider.overrideWithValue(platform.appPackages),
    webLinksProvider.overrideWithValue(platform.webLinks),
    windowEventsProvider.overrideWithValue(platform.windowEvents),
    if (desktop != null) ...[
      desktopBridgeProvider.overrideWithValue(desktop),
      browserLinkProvider.overrideWithValue(platform.browser),
      desktopSettingsStoreProvider.overrideWithValue(
        DesktopSettingsStore(File('${directory.path}/desktop_settings.json')),
      ),
      quickFillChoicesProvider.overrideWithValue(
        QuickFillChoices(store, sodium),
      ),
      lockedSiteIndexFileProvider.overrideWithValue(
        File('${directory.path}/kilitli_oneriler.bin'),
      ),
      neverSaveSitesFileProvider.overrideWithValue(
        File('${directory.path}/sorulmayacak_siteler.bin'),
      ),
    ],
    windowFrameProvider.overrideWithValue(platform.windowFrame),
    backupServiceProvider.overrideWithValue(
      BackupService(sodium: sodium, store: store),
    ),
    restoreServiceProvider.overrideWithValue(
      RestoreService(sodium: sodium, store: store),
    ),
    syncServiceProvider.overrideWith(
      (ref) => SyncService(
        store: store,
        codec: BackupCodec(sodium),
        sodium: sodium,
        transport: syncTransports(ref.read(driveAuthProvider)),
        device: autoBackupDevice,
        deviceName: platform.appPackages.deviceModel,
        now: () => DateTime.now().toUtc(),
      ),
    ),
    aesGcmProvider.overrideWithValue(platform.aesGcm),
    kdbxKdfProvider.overrideWithValue(platform.kdbxKdf),
    vaultServiceProvider.overrideWithValue(service),
    vaultTransactionProvider.overrideWithValue(store.transaction),
    loginRepositoryFactoryProvider.overrideWithValue(
      (session) =>
          LoginRepository(store: store, session: session, sodium: sodium),
    ),
    cardRepositoryFactoryProvider.overrideWithValue(
      (session) =>
          cardRepository(store: store, session: session, sodium: sodium),
    ),
    noteRepositoryFactoryProvider.overrideWithValue(
      (session) =>
          noteRepository(store: store, session: session, sodium: sodium),
    ),
    settingsRepositoryFactoryProvider.overrideWithValue(
      (session) => SettingsRepository(store: store, session: session),
    ),
    otpRepositoryFactoryProvider.overrideWithValue(
      (session) =>
          OtpRepository(store: store, session: session, sodium: sodium),
    ),
    recentRecordsStoreFactoryProvider.overrideWithValue(
      (session) =>
          RecentRecordsStore(store: store, session: session, sodium: sodium),
    ),
    syncMarksProvider.overrideWithValue(
      (session) => SyncMarks(store: store, session: session, sodium: sodium),
    ),
    initialVaultStatusProvider.overrideWithValue(
      await loadVaultStatus(service),
    ),
  ];
}

/// Kasa dosyasını açar; açılamıyorsa `null` döner ve hata ekranı gösterilir.
@visibleForTesting
VaultDatabase? openVaultDatabase(File file) {
  try {
    return VaultDatabase.openFile(file);
  } on UnsupportedSchemaException {
    return null;
  } on Exception catch (error) {
    if (_isUnreadable(error)) return null;
    rethrow;
  }
}

/// Başlangıç durumu: kurulmamış, kilitli ya da okunamıyor (bozuksa kalıcı,
/// meşgul gibi başka bir hatada geçici).
@visibleForTesting
Future<VaultStatus> loadVaultStatus(VaultService service) async {
  try {
    final header = await service.readHeader();
    return header == null ? const VaultNotSetUp() : VaultLocked(header);
  } on InvalidVaultHeaderException {
    return const VaultUnavailable();
  } on Exception catch (error) {
    if (_isUnreadable(error)) return const VaultUnavailable();
    return const VaultUnavailable(transient: true);
  }
}

/// Dosya SQLite değil ya da sayfaları bozuk. Hata yakalanmazsa uygulama
/// açılış ekranında kalırdı; bunun yerine hata ekranı gösterilir. Meşgul
/// gibi geçici hatalar buraya girmez: hata ekranı depolamayı temizlemeyi
/// önerir.
bool _isUnreadable(Object error) {
  const corrupt = 11; // SQLITE_CORRUPT
  const notADatabase = 26; // SQLITE_NOTADB
  final cause = error is DriftRemoteException ? error.remoteCause : error;
  if (cause is! sqlite.SqliteException) return false;
  final code = cause.resultCode & 0xff;
  return code == corrupt || code == notADatabase;
}
