import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/autofill/application/autofill_setup.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Ayarlar ekranı platformun yeteneklerine göre satır gösterir: Windows'ta
/// otomatik doldurma, passkey ve normal klavye satırları yok.
void main() {
  late SodiumSumo sodium;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  const androidOnly = [
    'Doldurma servisi',
    'Passkey sağlayıcısı',
    'Gizli olmayan kutularda normal klavye',
    'Doldurduktan sonra 2FA kodunu kopyala',
    'Uygulamanın sitesini internetten doğrula',
  ];

  Future<void> pumpSettings(
    WidgetTester tester,
    PlatformCapabilities capabilities,
  ) async {
    // Bütün satırlar aynı anda kurulsun diye ekran çok uzun.
    tester.view.physicalSize = const Size(800, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = FakeVaultService(sodium);
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      autofillSetup: FakeAutofillSetup(
        const AutofillSetupState(
          supported: true,
          enabled: true,
          passkeysSupported: true,
        ),
      ),
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(capabilities),
      ],
    );
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
  }

  testWidgets('Windows ayarlarında Android satırları yok', (tester) async {
    await pumpSettings(tester, PlatformCapabilities.windows);
    for (final title in androidOnly) {
      expect(find.text(title), findsNothing, reason: title);
    }
    expect(find.text('Şimdi kilitle'), findsOneWidget);
  });

  testWidgets('Android ayarlarında hepsi var', (tester) async {
    await pumpSettings(tester, PlatformCapabilities.android);
    for (final title in androidOnly) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
  });
}
