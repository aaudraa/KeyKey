import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_round_action.dart';

void main() {
  testWidgets('52lik daire, altında ad, 72 genişlik', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Center(
            child: KkRoundAction(
              icon: Icons.edit_outlined,
              label: 'Düzenle',
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(KkRoundAction)).width, 72);
    expect(
      tester.getSize(find.byKey(KkRoundAction.circleKey)),
      const Size(52, 52),
    );
    final circle = tester.widget<DecoratedBox>(
      find.byKey(KkRoundAction.circleKey),
    );
    expect(
      (circle.decoration as BoxDecoration).color,
      AppTheme.dark.extension<KkGlass>()!.surface2,
    );
    final label = tester.widget<Text>(find.text('Düzenle'));
    expect(label.style?.fontSize, 12.5);
    expect(label.style?.fontWeight, FontWeight.w600);
    await tester.tap(find.byType(KkRoundAction));
    expect(taps, 1);
  });

  testWidgets('seçili durum ekran okuyucuda açık/kapalı okunur', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: KkRoundAction(
              icon: Icons.star_rounded,
              label: 'Favori',
              selected: true,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Favori')),
      isSemantics(
        label: 'Favori',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
        isEnabled: true,
      ),
    );
    handle.dispose();
  });
}
