import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/features/vault/presentation/kasa_screen.dart';

/// Menüdeki Kasa sekmesinin simgesi: seçiliyse dolu, değilse çizgi.
Finder kasaTab() {
  final outlined = find.byIcon(Icons.wallet_outlined);
  return outlined.evaluate().isNotEmpty
      ? outlined
      : find.byIcon(Icons.wallet_rounded);
}

/// Kullanıcının yolu: menüden Kasa'ya (etkin sekmeye dokunmak bir üst
/// ekrana döner), oradan [label] listesine: bölüm başlığına dokunulur.
/// Kaydı olmayan türün bölümü özette yoktur; o zaman liste adresi açılır
/// (kullanıcı o türe "+" ile ulaşır).
Future<void> openKasaList(WidgetTester tester, String label) async {
  for (var i = 0; i < 4; i++) {
    if (find.byType(KasaScreen).hitTestable().evaluate().isNotEmpty) break;
    await tester.tap(kasaTab());
    await tester.pumpAndSettle();
  }
  final header = find.descendant(
    of: find.byType(KasaScreen),
    matching: find.text(label),
  );
  if (header.evaluate().isNotEmpty) {
    await tester.ensureVisible(header.first);
    await tester.pumpAndSettle();
    await tester.tap(header.first);
    await tester.pumpAndSettle();
    return;
  }
  final location = switch (label) {
    'Parolalar' || 'Passwords' => AppRoutes.logins,
    'Kartlar' || 'Cards' => AppRoutes.cards,
    'Notlar' || 'Notes' => AppRoutes.notes,
    _ => throw ArgumentError.value(label, 'label', 'Bilinmeyen liste'),
  };
  unawaited(
    GoRouter.of(tester.element(find.byType(KasaScreen))).push(location),
  );
  await tester.pumpAndSettle();
}
