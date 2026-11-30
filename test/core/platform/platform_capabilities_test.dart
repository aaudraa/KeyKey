import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';

void main() {
  test('Windows: Android özellikleri kapalı, masaüstü özellikleri açık', () {
    const windows = PlatformCapabilities.windows;
    expect(windows.autofill, isFalse);
    expect(windows.passkeys, isFalse);
    expect(windows.cameraQr, isFalse);
    expect(windows.appMatching, isFalse);
    expect(windows.plainKeyboardSetting, isFalse);
    expect(windows.playServices, isFalse);
    expect(windows.windowsHello, isTrue);
    expect(windows.wideLayout, isTrue);
    expect(windows.clipboardImage, isTrue);
  });

  test('Android: Android özellikleri açık, masaüstü özellikleri kapalı', () {
    const android = PlatformCapabilities.android;
    expect(android.autofill, isTrue);
    expect(android.passkeys, isTrue);
    expect(android.cameraQr, isTrue);
    expect(android.appMatching, isTrue);
    expect(android.plainKeyboardSetting, isTrue);
    expect(android.playServices, isTrue);
    expect(android.windowsHello, isFalse);
    expect(android.wideLayout, isFalse);
    expect(android.clipboardImage, isFalse);
  });
}
