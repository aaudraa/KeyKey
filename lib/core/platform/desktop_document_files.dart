import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:keykey/core/platform/document_files.dart';

/// Bilgisayarda dosya kaydetme ve açma: Windows'un kendi pencereleri
/// (`file_selector`) ve düz dosya işlemleri.
final class DesktopDocumentFiles implements DocumentFiles {
  new({
    Future<String?> Function(String suggestedName)? chooseSavePath,
    Future<String?> Function(List<String> extensions)? chooseOpenPath,
  }) : _chooseSavePath = chooseSavePath ?? _savePath,
       _chooseOpenPath = chooseOpenPath ?? _openPath;

  final Future<String?> Function(String suggestedName) _chooseSavePath;
  final Future<String?> Function(List<String> extensions) _chooseOpenPath;

  @override
  Future<DocumentSaveResult> save({
    required String suggestedName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    try {
      final String? path;
      try {
        path = await _chooseSavePath(suggestedName);
      } on Exception {
        return DocumentSaveResult.failed;
      }
      if (path == null || path.isEmpty) return DocumentSaveResult.cancelled;
      // Önce yanına ara dosya yazılıp doğrulanır, sonra yerine taşınır:
      // üzerine yazılan eski yedek yarım kalan bir yazmayla kaybolmaz.
      final part = File('$path.part');
      try {
        part.writeAsBytesSync(bytes, flush: true);
        if (!listEquals(part.readAsBytesSync(), bytes)) {
          _deleteQuietly(part);
          return DocumentSaveResult.failed;
        }
        part.renameSync(path);
        return DocumentSaveResult.saved;
      } on FileSystemException {
        _deleteQuietly(part);
        return DocumentSaveResult.failed;
      }
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  static void _deleteQuietly(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } on FileSystemException {
      // Yapılacak bir şey yok; asıl dosyaya dokunulmadı.
    }
  }

  @override
  Future<DocumentOpenResult> open({
    required List<String> mimeTypes,
    required int maxBytes,
  }) async {
    final String? path;
    try {
      path = await _chooseOpenPath(_extensions(mimeTypes));
    } on Exception {
      return const DocumentOpenFailed();
    }
    if (path == null || path.isEmpty) return const DocumentOpenCancelled();
    final file = File(path);
    try {
      if (file.lengthSync() > maxBytes) return const DocumentTooLarge();
      return DocumentOpened(file.readAsBytesSync());
    } on FileSystemException {
      return const DocumentOpenFailed();
    }
  }

  /// Windows'un seçicisi türü uzantıyla süzer; `*/*` her dosya.
  static List<String> _extensions(List<String> mimeTypes) => [
    for (final type in mimeTypes)
      if (type == 'text/plain') 'txt',
  ];

  static Future<String?> _savePath(String suggestedName) async =>
      (await getSaveLocation(suggestedName: suggestedName))?.path;

  static Future<String?> _openPath(List<String> extensions) async {
    final file = await openFile(
      acceptedTypeGroups: [
        if (extensions.isNotEmpty) XTypeGroup(extensions: extensions),
      ],
    );
    return file?.path;
  }
}
