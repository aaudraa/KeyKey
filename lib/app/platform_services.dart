import 'dart:io';
import 'dart:typed_data';

import 'package:keykey/core/platform/app_packages.dart';
import 'package:keykey/core/platform/backup_folders.dart';
import 'package:keykey/core/platform/desktop_backup_folders.dart';
import 'package:keykey/core/platform/desktop_document_files.dart';
import 'package:keykey/core/platform/document_files.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/core/platform/export_file_picker.dart';
import 'package:keykey/core/platform/pigeon_biometric_bridge.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/qr_image_reader.dart';
import 'package:keykey/core/platform/sensitive_clipboard.dart';
import 'package:keykey/core/platform/web_links.dart';
import 'package:keykey/core/platform/window_events.dart';
import 'package:keykey/core/platform/windows_import_crypto.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/biometric_bridge.dart';
import 'package:keykey/features/authenticator/data/import/aes_gcm.dart';
import 'package:keykey/features/authenticator/data/import/platform_aes_gcm.dart';
import 'package:keykey/features/backup/data/import/kdbx/kdbx_kdf.dart';
import 'package:keykey/features/backup/data/import/kdbx/platform_kdbx_kdf.dart';

/// Platforma özgü uygulamalar. `bootstrap` çalıştığı platformunkini seçer;
/// gerisi iki platformda aynıdır. Tasarım: `resources/docs/windows.md`,
/// "Platform ayrımı".
final class PlatformServices {
  const new({
    required this.capabilities,
    required this.biometric,
    required this.clipboard,
    required this.documents,
    required this.folders,
    required this.driveAuth,
    required this.appPackages,
    required this.webLinks,
    required this.windowEvents,
    required this.aesGcm,
    required this.kdbxKdf,
    required this.exportFiles,
    required this.qrImages,
  });

  final PlatformCapabilities capabilities;
  final BiometricBridge biometric;
  final SensitiveClipboard clipboard;
  final DocumentFiles documents;
  final BackupFolders folders;
  final DriveAuth driveAuth;
  final AppPackages appPackages;
  final WebLinks webLinks;
  final WindowEvents windowEvents;
  final AesGcmDecrypter aesGcm;
  final KdbxKdf kdbxKdf;
  final ExportFilePicker exportFiles;
  final QrImageReader qrImages;
}

/// Uygulamanın çalıştığı platformunki.
PlatformServices currentPlatformServices() =>
    Platform.isWindows ? windowsPlatformServices() : androidPlatformServices();

/// Android: Kotlin köprüleri.
PlatformServices androidPlatformServices() => PlatformServices(
  capabilities: PlatformCapabilities.android,
  biometric: PigeonBiometricBridge(),
  clipboard: PigeonSensitiveClipboard(),
  documents: PigeonDocumentFiles(),
  folders: PigeonBackupFolders(),
  driveAuth: PigeonDriveAuth(),
  appPackages: PigeonAppPackages(),
  webLinks: PigeonWebLinks(),
  windowEvents: const NoWindowEvents(),
  aesGcm: PlatformAesGcm(),
  kdbxKdf: PlatformKdbxKdf(),
  exportFiles: FileSelectorExportPicker(),
  qrImages: ZxingQrImageReader(),
);

/// Windows: pano, bağlantılar ve uygulama bilgisi C++ köprüleriyle (aynı
/// Pigeon sınıfları). Henüz Windows karşılığı olmayanlar kendini "yok"
/// sayar.
PlatformServices windowsPlatformServices() => PlatformServices(
  capabilities: PlatformCapabilities.windows,
  biometric: const _NoBiometric(),
  clipboard: PigeonSensitiveClipboard(),
  documents: DesktopDocumentFiles(),
  folders: DesktopBackupFolders(),
  driveAuth: const _NoDriveAuth(),
  appPackages: PigeonAppPackages(),
  webLinks: PigeonWebLinks(),
  windowEvents: PigeonWindowEvents(),
  aesGcm: const WindowsAesGcm(),
  kdbxKdf: const WindowsKdbxKdf(),
  // Windows'un seçicisi kullanıcının kendi dosyasını verir; silinmez.
  exportFiles: FileSelectorExportPicker(deletePickedFile: false),
  qrImages: ZxingQrImageReader(
    deletePickedFile: false,
    readClipboardImage: readClipboardImagePng,
  ),
);

final class _NoBiometric implements BiometricBridge {
  const new();

  @override
  Future<BiometricSupport> support() async => BiometricSupport.unavailable;

  @override
  Future<BiometricOutcome<StoredBiometricSlot>> wrap(
    Uint8List plainText,
    Uint8List associatedData,
    BiometricTexts texts,
  ) async => const BiometricFailed();

  @override
  Future<BiometricOutcome<Uint8List>> unwrap(
    StoredBiometricSlot slot,
    Uint8List associatedData,
    BiometricTexts texts,
  ) async => const BiometricFailed();

  @override
  Future<void> deleteKey() async {}
}

final class _NoDriveAuth implements DriveAuth {
  const new();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<String?> chooseAccount() async => null;

  @override
  Future<DriveAuthorization> authorize(
    String account, {
    required bool interactive,
  }) async => const DriveAuthUnavailable();

  @override
  Future<void> clearToken(String token) async {}
}
