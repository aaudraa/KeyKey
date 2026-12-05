import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/features/lock/presentation/lock_dial.dart';

/// Kilit ekranının kasa kadranı (tasarım belgesi, "Kilit ekranı").
void main() {
  Future<void> pumpDial(
    WidgetTester tester,
    LockDial dial, {
    bool noMotion = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: noMotion),
        child: Scaffold(body: Center(child: dial)),
      ),
    ),
  );

  /// Halkanın açısı, derece; 0..360.
  double ringDegrees(WidgetTester tester) {
    final m = tester.widget<Transform>(find.byKey(LockDial.ringKey)).transform;
    final degrees = math.atan2(m.entry(1, 0), m.entry(0, 0)) * 180 / math.pi;
    return (degrees + 360) % 360;
  }

  double knobScale(WidgetTester tester) => tester
      .widget<Transform>(find.byKey(LockDial.knobKey))
      .transform
      .entry(0, 0);

  testWidgets('üç karakter: halka 15° döner, işaret yerinde', (tester) async {
    await pumpDial(tester, const LockDial(turns: 0));
    expect(ringDegrees(tester), closeTo(0, 0.01));
    await pumpDial(tester, const LockDial(turns: 3));
    await tester.pumpAndSettle();
    expect(ringDegrees(tester), closeTo(15, 0.01));
    expect(tester.getSize(find.byType(LockDial)), const Size.square(248));
  });

  testWidgets('silince geri döner', (tester) async {
    await pumpDial(tester, const LockDial(turns: 4));
    await pumpDial(tester, const LockDial(turns: 1));
    await tester.pumpAndSettle();
    expect(ringDegrees(tester), closeTo(5, 0.01));
  });

  testWidgets('animasyonlar kapalıyken açılış tek karede biter', (
    tester,
  ) async {
    await pumpDial(tester, const LockDial(turns: 3), noMotion: true);
    await pumpDial(
      tester,
      const LockDial(turns: 3, state: LockDialState.opening),
      noMotion: true,
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(knobScale(tester), greaterThan(1));
  });

  testWidgets('animasyonla açılışta topuz büyür, halka hızla döner', (
    tester,
  ) async {
    await pumpDial(tester, const LockDial(turns: 3));
    await pumpDial(
      tester,
      const LockDial(turns: 3, state: LockDialState.opening),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(knobScale(tester), greaterThan(1));
  });

  testWidgets('yanlış parolada başa sarar', (tester) async {
    await pumpDial(tester, const LockDial(turns: 6));
    await pumpDial(
      tester,
      const LockDial(turns: 0, state: LockDialState.rejected),
    );
    await tester.pumpAndSettle();
    expect(ringDegrees(tester), closeTo(0, 0.01));
  });

  testWidgets('ekran okuyucu kadranı görmez', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDial(tester, const LockDial(turns: 2));
    expect(tester.getSemantics(find.byType(LockDial)).label, isEmpty);
    expect(
      find.descendant(
        of: find.byType(LockDial),
        matching: find.byType(ExcludeSemantics),
      ),
      findsWidgets,
    );
    handle.dispose();
  });

  testWidgets('küçük boyda topuz orantılı', (tester) async {
    await pumpDial(tester, const LockDial(turns: 0, size: 124));
    expect(tester.getSize(find.byType(LockDial)), const Size.square(124));
    expect(tester.getSize(find.byKey(LockDial.knobKey)).width, closeTo(84, 1));
  });
}
