import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/vault/biometric_bridge.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Windows'ta parmak izi yerine Windows Hello metinleri. Tasarım:
/// `resources/docs/windows.md`, "Windows Hello".
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
  });

  setUp(() => service = FakeVaultService(sodium));

  List<Override> windows() => [
    platformCapabilitiesProvider.overrideWithValue(
      PlatformCapabilities.windows,
    ),
  ];

  Future<void> pumpSettings(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(800, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      extraOverrides: overrides,
    );
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
  }

  testWidgets('Windows ayarlarında Windows Hello satırı', (tester) async {
    service.biometricSupportValue = BiometricSupport.available;
    await pumpSettings(tester, overrides: windows());
    expect(find.text('Windows Hello ile aç'), findsOneWidget);
    expect(find.text('Parmak iziyle aç'), findsNothing);
  });

  testWidgets('Windows Hello kurulu değilse Windows ayarına yönlendirir', (
    tester,
  ) async {
    service.biometricSupportValue = BiometricSupport.notEnrolled;
    await pumpSettings(tester, overrides: windows());
    expect(find.textContaining('Oturum açma seçenekleri'), findsOneWidget);
    expect(find.textContaining('parmak izi ekle'), findsNothing);
  });

  testWidgets('Android ayarlarında parmak izi satırı', (tester) async {
    service.biometricSupportValue = BiometricSupport.available;
    await pumpSettings(tester);
    expect(find.text('Parmak iziyle aç'), findsOneWidget);
    expect(find.text('Windows Hello ile aç'), findsNothing);
  });

  testWidgets('Windows kilit ekranında Windows Hello düğmesi ve uyarısı', (
    tester,
  ) async {
    service
      ..biometricSupportValue = BiometricSupport.available
      ..biometricEnabled = true
      ..nextBiometric = const BiometricInvalidated();
    await pumpKeyKey(
      tester,
      status: VaultLocked(service.header),
      service: service,
      extraOverrides: windows(),
    );
    expect(find.textContaining('Windows Hello değişti'), findsOneWidget);
    expect(find.textContaining('parmak izleri'), findsNothing);
  });

  testWidgets('Windows kilit ekranında düğmenin adı Windows Hello', (
    tester,
  ) async {
    service
      ..biometricSupportValue = BiometricSupport.available
      ..biometricEnabled = true;
    await pumpKeyKey(
      tester,
      status: VaultLocked(service.header),
      service: service,
      extraOverrides: windows(),
    );
    expect(find.byTooltip('Windows Hello kullan'), findsOneWidget);
    expect(find.byTooltip('Parmak izi kullan'), findsNothing);
  });
}
