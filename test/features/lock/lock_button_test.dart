import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Dört ana ekranın üst satırında kilit düğmesi (tasarım belgesi).
void main() {
  late SodiumSumo sodium;
  setUpAll(() async => sodium = await SodiumSumoInit.init());

  for (final location in [
    AppRoutes.home,
    AppRoutes.vault,
    AppRoutes.authenticator,
    AppRoutes.settings,
  ]) {
    testWidgets('$location: üstte kilit düğmesi kasayı kilitler', (
      tester,
    ) async {
      final service = FakeVaultService(sodium);
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        location: location,
        settle: false,
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final button = find.byTooltip('Şimdi kilitle');
      expect(button, findsOneWidget);
      expect(
        find.ancestor(of: button, matching: find.byType(AppBar)),
        findsOneWidget,
      );
      final container = ProviderScope.containerOf(tester.element(button));
      await tester.tap(button);
      await tester.pump();
      expect(container.read(vaultControllerProvider), isA<VaultLocked>());
    });
  }
}
