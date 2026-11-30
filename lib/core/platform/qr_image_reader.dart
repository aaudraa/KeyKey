import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_zxing/core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Görselden QR okumanın sonucu.
sealed class QrImageResult {
  const new();
}

/// Kullanıcı görsel seçmedi.
final class QrImageCancelled extends QrImageResult {
  const new();
}

/// Görselde okunabilen QR yok veya görsel açılamadı.
final class QrImageNotFound extends QrImageResult {
  const new();
}

/// Panoda görsel yok (ya da bu platformda pano okunamıyor).
final class QrClipboardEmpty extends QrImageResult {
  const new();
}

final class QrImageRead extends QrImageResult {
  const new(this.text);

  final String text;
}

/// Kullanıcının seçtiği görseldeki ya da panodaki görselin QR kodunu okur.
abstract interface class QrImageReader {
  Future<QrImageResult> pickAndRead();

  /// Panodaki görsel (Windows'ta Win+Shift+S ile kesilen ekran parçası).
  Future<QrImageResult> readClipboard();
}

/// Android'in fotoğraf seçicisini ya da Windows'un dosya açma penceresini
/// kullanır, depolama izni gerekmez.
///
/// Android'de `image_picker` seçilen görseli uygulamanın önbelleğine
/// kopyalar. Görselde gizli anahtar olduğu için kopya okunur okunmaz silinir.
/// Windows'ta seçici kullanıcının kendi dosyasını verir; o silinmez
/// ([deletePickedFile] `false`).
final class ZxingQrImageReader implements QrImageReader {
  new({
    ImagePicker? picker,
    this.deletePickedFile = true,
    this._readClipboardImage,
    this._clearClipboardImage,
  }) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Seçilen görsel KeyKey'in geçici kopyası mı; öyleyse okununca silinir.
  final bool deletePickedFile;

  /// Panodaki görselin PNG baytları; yoksa pano bu platformda okunmaz.
  final Future<Uint8List?> Function()? _readClipboardImage;

  /// Okunan görsel panoda hâlâ duruyorsa panoyu temizler. QR okununca
  /// çağrılır: 2FA anahtarı panoda ve Windows'un pano geçmişinde kalmasın.
  final Future<void> Function()? _clearClipboardImage;

  /// Görsel küçültülmeden, ters renkliler de denenerek okunur: çok hesaplı
  /// Google Authenticator QR'ları küçültülünce okunamayabiliyor.
  static const _reader = BarcodeReader(formats: {BarcodeFormat.qrCode});

  @override
  Future<QrImageResult> pickAndRead() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (file == null) return const QrImageCancelled();
    return await readFile(file);
  }

  @override
  Future<QrImageResult> readClipboard() async {
    final read = _readClipboardImage;
    if (read == null) return const QrClipboardEmpty();
    final Uint8List? bytes;
    try {
      bytes = await read();
    } on Exception {
      return const QrClipboardEmpty();
    }
    if (bytes == null || bytes.isEmpty) return const QrClipboardEmpty();
    final QrImageResult result;
    try {
      result = await _readBytes(bytes);
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
    if (result is QrImageRead) {
      try {
        await _clearClipboardImage?.call();
      } on Exception {
        // Pano o an başka bir programda açık; görsel panoda kalır.
      }
    }
    return result;
  }

  /// [file]'daki QR'ı okur; geçici kopyaysa dosyayı siler.
  Future<QrImageResult> readFile(XFile file) async {
    try {
      return await _readBytes(await file.readAsBytes());
    } finally {
      if (deletePickedFile) await _delete(file.path);
    }
  }

  static Future<QrImageResult> _readBytes(Uint8List bytes) async {
    try {
      final code = await _reader.read(bytes);
      return code == null ? const QrImageNotFound() : QrImageRead(code.text);
    } on ZxingException {
      // Bozuk ya da desteklenmeyen görsel.
      return const QrImageNotFound();
    }
  }

  static Future<void> _delete(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Zaten yoksa sorun değil.
    }
  }
}

/// Windows'ta panodaki görsel, C++ köprüsünden. Pigeon salt okunur bir
/// dizi verir; okuyan sıfırlayabilsin diye kopyalanır.
Future<Uint8List?> readClipboardImagePng([ClipboardApi? api]) async {
  final bytes = await (api ?? ClipboardApi()).readImagePng();
  return bytes == null ? null : Uint8List.fromList(bytes);
}

/// `main` doldurur, testler kendi okuyucusunu verir.
final qrImageReaderProvider = Provider<QrImageReader>(
  (ref) => throw UnimplementedError('Görsel okuyucu sağlanmadı.'),
);
