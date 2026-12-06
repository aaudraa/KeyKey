import 'dart:io';

/// "Bu cihazdaki kasa başka bir cihazdan silindi" bayrağını saklar.
abstract interface class RemoteWipeNoticeStore {
  Future<void> write();
  Future<void> clear();
}

/// Bayrak kasanın dışında, şifresiz bir dosyada durur: kasa silindiği için
/// içine yazılamaz. Dosyada yalnızca bir işaret vardır, içerik taşımaz.
/// Tasarım: resources/docs/senkron-durdurma.md, "Kasanın silinmesi".
final class FileRemoteWipeNoticeStore implements RemoteWipeNoticeStore {
  new(this._file);

  final File _file;

  /// Dosya okunamıyorsa bayrak yok sayılır.
  Future<bool> read() async {
    try {
      return _file.existsSync();
    } on FileSystemException {
      return false;
    }
  }

  @override
  Future<void> write() => _file.writeAsString('1', flush: true);

  @override
  Future<void> clear() async {
    try {
      await _file.delete();
    } on PathNotFoundException {
      // Zaten yok.
    }
  }
}
