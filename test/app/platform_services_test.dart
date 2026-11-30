import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/platform_services.dart';
import 'package:keykey/core/platform/desktop_backup_folders.dart';
import 'package:keykey/core/platform/desktop_document_files.dart';
import 'package:keykey/core/platform/export_file_picker.dart';
import 'package:keykey/core/platform/pigeon_biometric_bridge.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/qr_image_reader.dart';
import 'package:keykey/core/platform/window_events.dart';

void main() {
  // Windows olayları kanal dinleyicisi kurar.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Android servisleri Android yetenekleriyle gelir', () {
    final services = androidPlatformServices();
    expect(services.capabilities, same(PlatformCapabilities.android));
    expect(services.windowEvents, isA<NoWindowEvents>());
  });

  test('Windows servisleri Windows yetenekleriyle gelir', () {
    final services = windowsPlatformServices();
    expect(services.capabilities, same(PlatformCapabilities.windows));
    expect(services.windowEvents, isA<PigeonWindowEvents>());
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

  test('Windows köprüsü olmayan özellikler kendini yok sayar', () async {
    // Drive (Görev 9) gelene kadar.
    final services = windowsPlatformServices();
    expect(await services.driveAuth.isAvailable(), isFalse);
  });
}
