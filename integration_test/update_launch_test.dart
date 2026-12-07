import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Uygulamanın içinden güncellemenin son adımı: KeyKey kurucuyu sessiz
/// başlatır ve kapanır, kurucu bitince KeyKey yeniden açılır. CI listesinde
/// değil, yalnızca elle (plan, Görev 10). Kurucu `%TEMP%` altında
/// `keykey-guncelleme` ile başlayan bir klasörde durmalı:
///
/// ```sh
/// flutter test -d windows integration_test/update_launch_test.dart ///   --dart-define=KK_INSTALLER=C:/.../keykey-guncellemeX/KeyKey-1.0.1-windows-x64-kurulum.exe
/// ```
///
/// Uygulama kapandığı için flutter test bağlantının koptuğunu bildirir;
/// sonuç Programlar listesindeki sürüm ve yeniden açılan KeyKey'dir.
/// Kurucu verilmezse yalnızca yanlış yerdeki kurucunun reddi sınanır.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const installer = String.fromEnvironment('KK_INSTALLER');

  testWidgets('kurucu başlar, uygulama kapanır', (tester) async {
    expect(installer, isNotEmpty, reason: 'KK_INSTALLER verilmedi');
    expect(File(installer).existsSync(), isTrue);
    await DesktopApi().launchInstallerAndExit(installer);
    // Pencere kapanınca süreç biter; buraya gelinirse uygulama kapanmadı.
    await Future<void>.delayed(const Duration(seconds: 30));
    fail('uygulama kapanmadı');
  }, skip: installer.isEmpty);

  testWidgets('beklenmeyen yerdeki kurucu reddedilir', (tester) async {
    final elsewhere = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'KeyKey-1.0.0-windows-x64-kurulum.exe',
    )..writeAsBytesSync([0x4D, 0x5A]);
    addTearDown(elsewhere.deleteSync);
    await expectLater(
      DesktopApi().launchInstallerAndExit(elsewhere.path),
      throwsA(isA<PlatformException>()),
    );
  }, skip: installer.isNotEmpty);
}
