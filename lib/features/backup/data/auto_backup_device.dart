import 'dart:io';

import 'package:keykey/features/backup/application/auto_backup_files.dart';

/// Bu kurulumun otomatik yedek cihaz kimliği: kasanın dışında, uygulamanın
/// kendi klasöründe duran altı onaltılık karakter. Gizli değildir, yalnızca
/// aynı klasörü kullanan iki kurulumun yedeklerini ayırır. Yedekle taşınmaz;
/// uygulama yeniden kurulunca yenisi üretilir ve eski kimliğin dosyaları
/// budanmaz.
///
/// Dosya yoksa ya da içeriği geçersizse [random]'dan üç bayt alınıp yazılır.
Future<String> readOrCreateAutoBackupDevice(
  File file, {
  required List<int> Function(int length) random,
}) async {
  // Okuma ya da yazma hatası uygulamanın açılmasını engellemez: kimlik
  // yalnızca otomatik yedeğin adında kullanılır.
  try {
    if (file.existsSync()) {
      final stored = (await file.readAsString()).trim();
      if (AutoBackupFiles.isDevice(stored)) return stored;
    }
  } on FileSystemException {
    // Geçersiz içerik ya da okunamayan dosya: yenisi üretilir.
  }
  final id = [
    for (final byte in random(3)) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
  try {
    await file.writeAsString(id, flush: true);
  } on FileSystemException {
    // Yazılamadı; bu açılışta bellekteki kimlik kullanılır.
  }
  return id;
}
