import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/platform_services.dart';
import 'package:keykey/core/platform/desktop_backup_folders.dart';
import 'package:keykey/core/platform/desktop_document_files.dart';
import 'package:keykey/core/platform/desktop_drive_auth.dart';
import 'package:keykey/core/platform/export_file_picker.dart';
import 'package:keykey/core/platform/pigeon_biometric_bridge.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/qr_image_reader.dart';
import 'package:keykey/core/platform/web_links.dart';
import 'package:keykey/core/platform/window_events.dart';
import 'package:keykey/core/platform/window_frame.dart';
import 'package:keykey/core/storage/vault_database.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:sodium/sodium_sumo.dart';

void main() {
  // Windows olayları kanal dinleyicisi kurar.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Android servisleri Android yetenekleriyle gelir', () {
    final services = androidPlatformServices();
    expect(services.capabilities, same(PlatformCapabilities.android));
    expect(services.windowEvents, isA<NoWindowEvents>());
    expect(services.windowFrame, isA<NoWindowFrame>());
  });

  test('Windows servisleri Windows yetenekleriyle gelir', () {
    final services = windowsPlatformServices();
    expect(services.capabilities, same(PlatformCapabilities.windows));
    expect(services.windowEvents, isA<PigeonWindowEvents>());
    expect(services.windowFrame, isA<PigeonWindowFrame>());
    expect(services.documents, isA<DesktopDocumentFiles>());
    expect(services.folders, isA<DesktopBackupFolders>());
    expect(
      (services.exportFiles as FileSelectorExportPicker).deletePickedFile,
      isFalse,
    );
    expect((services.qrImages as ZxingQrImageReader).deletePickedFile, isFalse);
  });

  test('Windows Hello C++ köprüsüne bağlı', () {
    expect(windowsPlatformServices().biometric, isA<PigeonBiometricBridge>());
  });

  test(
    'Windows Drive izni masaüstü girişiyle; istemci kimliği yoksa kapalı',
    () async {
      final sodium = await SodiumSumoInit.init();
      final database = VaultDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final auth = windowsPlatformServices().driveAuth(
        store: VaultStore(database),
        sodium: sodium,
        session: () => null,
      );
      expect(auth, isA<DesktopDriveAuth>());
      // Testler istemci kimliği vermeden derlenir.
      expect(await auth.isAvailable(), isFalse);
      expect(
        desktopGoogleAuth(PigeonWebLinks(), clientId: 'x', clientSecret: 'y'),
        isNotNull,
      );
      expect(desktopGoogleAuth(PigeonWebLinks(), clientSecret: 'y'), isNull);
    },
  );

  test('masaüstü Google istemcisi: kimlikteki görünmez karakterler atılır', () {
    // 1.15.0'da GitHub sırlarının başında U+FEFF (BOM) vardı; Google bu
    // kimliği tanımadı ve Store sürümü Drive'a bağlanamadı.
    final bom = String.fromCharCode(0xFEFF);
    final auth = desktopGoogleAuth(
      PigeonWebLinks(),
      clientId: '${bom}1-abc.apps.googleusercontent.com\r\n',
      clientSecret: '${bom}GOCSPX-sir \n',
    );
    expect(auth!.clientId, '1-abc.apps.googleusercontent.com');
    expect(auth.clientSecret, 'GOCSPX-sir');
    expect(
      desktopGoogleAuth(
        PigeonWebLinks(),
        clientId: '$bom \n',
        clientSecret: 'y',
      ),
      isNull,
    );
  });
}
