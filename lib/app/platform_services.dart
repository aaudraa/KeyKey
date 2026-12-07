import 'dart:io';

import 'package:keykey/core/network/google_desktop_auth.dart';
import 'package:keykey/core/platform/app_packages.dart';
import 'package:keykey/core/platform/backup_folders.dart';
import 'package:keykey/core/platform/browser_link.dart';
import 'package:keykey/core/platform/desktop_backup_folders.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/desktop_document_files.dart';
import 'package:keykey/core/platform/desktop_drive_auth.dart';
import 'package:keykey/core/platform/document_files.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/core/platform/export_file_picker.dart';
import 'package:keykey/core/platform/pigeon_biometric_bridge.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/qr_image_reader.dart';
import 'package:keykey/core/platform/sensitive_clipboard.dart';
import 'package:keykey/core/platform/web_links.dart';
import 'package:keykey/core/platform/window_events.dart';
import 'package:keykey/core/platform/window_frame.dart';
import 'package:keykey/core/platform/windows_import_crypto.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/biometric_bridge.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/authenticator/data/import/aes_gcm.dart';
import 'package:keykey/features/authenticator/data/import/platform_aes_gcm.dart';
import 'package:keykey/features/backup/data/import/kdbx/kdbx_kdf.dart';
import 'package:keykey/features/backup/data/import/kdbx/platform_kdbx_kdf.dart';
import 'package:sodium/sodium_sumo.dart';

/// Drive izni kasa deposuna ve açık oturuma bağlı olabilir (masaüstünde
/// yenileme jetonu kasada şifreli); `bootstrap` depo açılınca kurar.
typedef DriveAuthFactory = DriveAuth Function({
  required VaultStore store,
  required SodiumSumo sodium,
  required VaultSession? Function() session,
});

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
    required this.windowFrame,
    required this.aesGcm,
    required this.kdbxKdf,
    required this.exportFiles,
    required this.qrImages,
    this.desktop,
    this.browser,
  });

  final PlatformCapabilities capabilities;
  final BiometricBridge biometric;
  final SensitiveClipboard clipboard;
  final DocumentFiles documents;
  final BackupFolders folders;
  final DriveAuthFactory driveAuth;
  final AppPackages appPackages;
  final WebLinks webLinks;
  final WindowEvents windowEvents;
  final WindowFrame windowFrame;
  final AesGcmDecrypter aesGcm;
  final KdbxKdf kdbxKdf;
  final ExportFilePicker exportFiles;
  final QrImageReader qrImages;

  /// Windows masaüstü köprüsü; Android'de `null`.
  final DesktopBridge? desktop;

  /// Zen eklentisinin borusu; Android'de `null`.
  final BrowserLink? browser;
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
  driveAuth: ({required store, required sodium, required session}) =>
      PigeonDriveAuth(),
  appPackages: PigeonAppPackages(),
  webLinks: PigeonWebLinks(),
  windowEvents: const NoWindowEvents(),
  windowFrame: const NoWindowFrame(),
  aesGcm: PlatformAesGcm(),
  kdbxKdf: PlatformKdbxKdf(),
  exportFiles: FileSelectorExportPicker(),
  qrImages: ZxingQrImageReader(),
);

/// Windows: C++ köprüleri (aynı Pigeon sınıfları) ve masaüstü
/// uygulamaları.
PlatformServices windowsPlatformServices() => PlatformServices(
  capabilities: PlatformCapabilities.windows,
  biometric: PigeonBiometricBridge(),
  clipboard: PigeonSensitiveClipboard(),
  documents: DesktopDocumentFiles(),
  folders: DesktopBackupFolders(),
  driveAuth: ({required store, required sodium, required session}) =>
      DesktopDriveAuth(
        store: store,
        sodium: sodium,
        session: session,
        google: desktopGoogleAuth(PigeonWebLinks()),
      ),
  appPackages: PigeonAppPackages(),
  webLinks: PigeonWebLinks(),
  windowEvents: PigeonWindowEvents(),
  windowFrame: PigeonWindowFrame(),
  aesGcm: const WindowsAesGcm(),
  kdbxKdf: const WindowsKdbxKdf(),
  // Windows'un seçicisi kullanıcının kendi dosyasını verir; silinmez.
  exportFiles: FileSelectorExportPicker(deletePickedFile: false),
  qrImages: ZxingQrImageReader(
    deletePickedFile: false,
    readClipboardImage: readClipboardImagePng,
    clearClipboardImage: ClipboardApi().clearReadImage,
  ),
  desktop: DesktopBridge(DesktopApi()),
  browser: BrowserLink(BrowserApi()),
);

/// Masaüstü Google istemcisi; derlemede `--dart-define` ile verilir, depoda
/// durmaz (resources/docs/windows.md, "İstemci kimliği").
const _desktopClientId = String.fromEnvironment(
  'KEYKEY_GOOGLE_DESKTOP_CLIENT_ID',
);
const _desktopClientSecret = String.fromEnvironment(
  'KEYKEY_GOOGLE_DESKTOP_CLIENT_SECRET',
);

/// İstemci kimliği olmadan derlenen sürümde `null`: Drive "Bu derlemede
/// Google Drive yok" ile kapalı görünür.
///
/// Baştaki ve sondaki boşluk ile U+FEFF (BOM) atılır: 1.15.0'da sırlar
/// BOM'la girilmişti ve Google kimliği tanımadı. Yayın zinciri de böyle bir
/// sırla derlemeyi durdurur.
GoogleDesktopAuth? desktopGoogleAuth(
  WebLinks links, {
  String clientId = _desktopClientId,
  String clientSecret = _desktopClientSecret,
}) {
  final id = clientId.trim();
  final secret = clientSecret.trim();
  return id.isEmpty || secret.isEmpty
      ? null
      : GoogleDesktopAuth(
          clientId: id,
          clientSecret: secret,
          openBrowser: links.open,
        );
}
