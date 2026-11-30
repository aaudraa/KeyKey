import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/export_file_picker.dart';

/// Android'de seçici dosyanın geçici kopyasını verir, KeyKey okuyunca siler.
/// Windows'ta seçici kullanıcının kendi dosyasını verir; o silinmemeli.
void main() {
  late Directory root;
  late File picked;

  setUp(() {
    root = Directory.systemTemp.createTempSync('kk_secici_');
    picked = File('${root.path}${Platform.pathSeparator}aegis.json')
      ..writeAsStringSync('{}');
  });
  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('kopya veren seçicide okunan dosya silinir', () async {
    final picker = FileSelectorExportPicker(
      chooseFile: () async => XFile(picked.path),
    );
    expect(await picker.pickAndRead(), isA<ExportFileRead>());
    expect(picked.existsSync(), isFalse);
  });

  test('kullanıcının dosyasını veren seçicide dosya ve klasör kalır', () async {
    final picker = FileSelectorExportPicker(
      chooseFile: () async => XFile(picked.path),
      deletePickedFile: false,
    );
    expect(await picker.pickAndRead(), isA<ExportFileRead>());
    expect(picked.existsSync(), isTrue);
    expect(root.existsSync(), isTrue);
  });
}
