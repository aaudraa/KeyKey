import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:keykey/core/platform/qr_image_reader.dart';

/// Görseli kendi dosyasından veren seçici (Windows'taki gibi).
final class _Picker extends ImagePicker {
  new(this.path);

  final String path;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile(path);
}

void main() {
  late Directory root;
  late File picked;

  setUp(() {
    root = Directory.systemTemp.createTempSync('kk_qr_');
    picked = File('${root.path}${Platform.pathSeparator}ekran.png')
      ..writeAsBytesSync([1, 2, 3]);
  });
  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('kopya veren seçicide okunan görsel silinir', () async {
    final reader = ZxingQrImageReader(picker: _Picker(picked.path));
    await reader.pickAndRead();
    expect(picked.existsSync(), isFalse);
  });

  test('kullanıcının dosyasını veren seçicide görsel kalır', () async {
    final reader = ZxingQrImageReader(
      picker: _Picker(picked.path),
      deletePickedFile: false,
    );
    await reader.pickAndRead();
    expect(picked.existsSync(), isTrue);
  });

  test('panoda görsel yoksa boş sonucu', () async {
    final reader = ZxingQrImageReader(readClipboardImage: () async => null);
    expect(await reader.readClipboard(), isA<QrClipboardEmpty>());
  });

  test('pano okunamıyorsa (Android) boş sonucu', () async {
    final reader = ZxingQrImageReader();
    expect(await reader.readClipboard(), isA<QrClipboardEmpty>());
  });

  test('panodaki görselin baytları okunduktan sonra sıfırlanır; QR '
      'yoksa pano temizlenmez', () async {
    final bytes = Uint8List.fromList([9, 9, 9]);
    var cleared = 0;
    final reader = ZxingQrImageReader(
      readClipboardImage: () async => bytes,
      clearClipboardImage: () async => cleared++,
    );
    // Geçersiz görsel: QR yok.
    expect(await reader.readClipboard(), isA<QrImageNotFound>());
    expect(bytes, everyElement(0));
    expect(cleared, 0);
  });
}
