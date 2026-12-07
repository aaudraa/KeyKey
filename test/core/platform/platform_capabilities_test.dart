import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';

void main() {
  test('Windows: Android özellikleri kapalı, masaüstü özellikleri açık', () {
    const windows = PlatformCapabilities.windows;
    expect(windows.autofill, isFalse);
    expect(windows.passkeys, isFalse);
    expect(windows.cameraQr, isFalse);
    expect(windows.plainKeyboardSetting, isFalse);
    expect(windows.playServices, isFalse);
    expect(windows.windowsHello, isTrue);
    expect(windows.wideLayout, isTrue);
    expect(windows.clipboardImage, isTrue);
    expect(windows.quickFill, isTrue);
    expect(windows.runAtStartup, isTrue);
    expect(windows.updateCheck, isTrue);
  });

  test('Store (MSIX) paketi: başlangıç ve güncelleme denetimi yok', () {
    final packaged = PlatformCapabilities.windows.packaged();
    expect(packaged.quickFill, isTrue);
    expect(packaged.runAtStartup, isFalse);
    expect(packaged.updateCheck, isFalse);
    expect(packaged.windowsHello, isTrue);
    expect(packaged.desktopLockRules, isTrue);
  });

  test('Android: Android özellikleri açık, masaüstü özellikleri kapalı', () {
    const android = PlatformCapabilities.android;
    expect(android.autofill, isTrue);
    expect(android.passkeys, isTrue);
    expect(android.cameraQr, isTrue);
    expect(android.plainKeyboardSetting, isTrue);
    expect(android.playServices, isTrue);
    expect(android.windowsHello, isFalse);
    expect(android.wideLayout, isFalse);
    expect(android.clipboardImage, isFalse);
    expect(android.quickFill, isFalse);
    expect(android.runAtStartup, isFalse);
    expect(android.updateCheck, isFalse);
  });
}
