import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/presentation/card_face.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

void main() {
  final id = Uint8List.fromList(List.generate(16, (i) => 200 - i));

  testWidgets('kart yüzü kartın renginde degrade, yazılar beyaz', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('tr'),
        home: Scaffold(
          body: CardFace(
            id: id,
            content: CardContent(
              name: 'Maaş kartı',
              number: '4111111111111111',
              cardholder: 'FURKAN',
            ),
            now: DateTime(2026, 12, 4),
          ),
        ),
      ),
    );
    final tone = itemToneOf(itemColorFor(id), Brightness.light);
    final face = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(CardFace),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((d) => d.gradient != null);
    final gradient = face.gradient! as LinearGradient;
    expect(gradient.colors, [tone.faceStart, tone.faceEnd]);
    expect(face.borderRadius, const BorderRadius.all(Radius.circular(22)));
    final holder = tester.widget<Text>(find.text('FURKAN'));
    expect(holder.style?.color, Colors.white);
  });
}
