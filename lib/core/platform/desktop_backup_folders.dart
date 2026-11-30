import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:keykey/core/platform/backup_folders.dart';

/// Bilgisayarda otomatik yedek klasörü: Windows'un klasör seçicisi ve düz
/// dosya işlemleri. Klasör `file:///` adresiyle saklanır; Android'deki gibi
/// kalıcı izin gerekmez. Android'den gelen `content://` adresine erişilemez,
/// kullanıcı klasörü yeniden seçer.
final class DesktopBackupFolders implements BackupFolders {
  new({Future<String?> Function()? chooseDirectory})
    : _chooseDirectory = chooseDirectory ?? getDirectoryPath;

  final Future<String?> Function() _chooseDirectory;

  /// Yazılabilirlik denemesinin geçici dosyası.
  static const _probeName = '.keykey-yazma-denemesi';

  @override
  Future<FolderPick> pick() async {
    final String? path;
    try {
      path = await _chooseDirectory();
    } on Exception {
      return const FolderPickFailed();
    }
    if (path == null || path.isEmpty) return const FolderPickCancelled();
    // Ayar kaydı yalnızca `file:///C:/…` biçimini okur (AutoBackupFolder).
    if (!_drivePath.hasMatch(path)) return const FolderPickNetwork();
    final segments = Uri.directory(path).pathSegments
        .where((segment) => segment.isNotEmpty);
    return FolderPicked(
      uri: Uri.directory(path).toString(),
      name: segments.isEmpty ? path : segments.last,
    );
  }

  @override
  Future<bool> hasAccess(String uri) async {
    final directory = _directory(uri);
    if (directory == null || !directory.existsSync()) return false;
    final probe = File(_join(directory, _probeName));
    try {
      probe
        ..writeAsBytesSync(const [0], flush: true)
        ..deleteSync();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  @override
  Future<List<String>?> list(String uri) async {
    final directory = _directory(uri);
    if (directory == null || !directory.existsSync()) return null;
    try {
      return [
        for (final entity in directory.listSync(followLinks: false))
          if (entity is File) entity.uri.pathSegments.last,
      ];
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<bool> write(String uri, String name, Uint8List bytes) async {
    try {
      final directory = _directory(uri);
      if (directory == null || !_isPlainName(name)) return false;
      final file = File(_join(directory, name));
      try {
        file.writeAsBytesSync(bytes, flush: true);
        return listEquals(file.readAsBytesSync(), bytes);
      } on FileSystemException {
        return false;
      }
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  @override
  Future<int> delete(String uri, List<String> names) async {
    final directory = _directory(uri);
    if (directory == null) return 0;
    var deleted = 0;
    for (final name in names) {
      if (!_isPlainName(name)) continue;
      final file = File(_join(directory, name));
      try {
        if (file.existsSync()) {
          file.deleteSync();
          deleted++;
        }
      } on FileSystemException {
        // Silinemeyen dosya bir sonraki yedekte yeniden denenir.
      }
    }
    return deleted;
  }

  @override
  Future<void> release(String uri) async {}

  static final _windowsFolder = RegExp('^file:///[A-Za-z]:/');
  static final _drivePath = RegExp(r'^[A-Za-z]:[\\/]');

  /// Yalnızca Windows sürücüsündeki bir klasörün `file:///C:/…` adresi.
  static Directory? _directory(String uri) {
    if (!_windowsFolder.hasMatch(uri)) return null;
    final parsed = Uri.tryParse(uri);
    if (parsed == null) return null;
    return Directory(parsed.toFilePath(windows: true));
  }

  static String _join(Directory directory, String name) {
    final path = directory.path;
    return path.endsWith(Platform.pathSeparator)
        ? '$path$name'
        : '$path${Platform.pathSeparator}$name';
  }

  /// Klasörün dışına çıkamayan düz bir dosya adı.
  static bool _isPlainName(String name) =>
      name.isNotEmpty &&
      name != '.' &&
      name != '..' &&
      !name.contains('/') &&
      !name.contains(r'\') &&
      !name.contains(':');
}
