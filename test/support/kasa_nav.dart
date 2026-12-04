import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/vault/presentation/kasa_screen.dart';

/// Menüdeki Kasa sekmesinin simgesi: seçiliyse dolu, değilse çizgi.
Finder kasaTab() {
  final outlined = find.byIcon(Icons.wallet_outlined);
  return outlined.evaluate().isNotEmpty
      ? outlined
      : find.byIcon(Icons.wallet_rounded);
}

/// Kullanıcının yolu: menüden Kasa'ya (etkin sekmeye dokunmak bir üst
/// ekrana döner), oradan [label] listesine.
Future<void> openKasaList(WidgetTester tester, String label) async {
  for (var i = 0; i < 4; i++) {
    if (find.byType(KasaScreen).hitTestable().evaluate().isNotEmpty) break;
    await tester.tap(kasaTab());
    await tester.pumpAndSettle();
  }
  await tester.tap(
    find.descendant(of: find.byType(KasaScreen), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}
