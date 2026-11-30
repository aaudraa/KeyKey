import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/platform_services.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/vault/biometric_bridge.dart';

void main() {
  test('Android servisleri Android yetenekleriyle gelir', () {
    final services = androidPlatformServices();
    expect(services.capabilities, same(PlatformCapabilities.android));
  });

  test('Windows servisleri Windows yetenekleriyle gelir', () {
    final services = windowsPlatformServices();
    expect(services.capabilities, same(PlatformCapabilities.windows));
  });

  test('Windows köprüsü olmayan özellikler kendini yok sayar', () async {
    // Windows Hello (Görev 7) ve Drive (Görev 9) gelene kadar.
    final services = windowsPlatformServices();
    expect(await services.biometric.support(), BiometricSupport.unavailable);
    expect(await services.driveAuth.isAvailable(), isFalse);
  });
}
