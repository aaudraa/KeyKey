import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_tile.dart';

final _id = Uint8List.fromList(List.generate(16, (i) => i * 3));

Widget _host(Widget child, {double textScale = 1}) => MaterialApp(
  theme: AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('karo 104×88, kaydın renginde, baş harf 34/800', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        KkTile(id: _id, name: 'Banka', subtitle: 'furkan', onTap: () => taps++),
      ),
    );
    final tone = itemToneOf(itemColorFor(_id), Brightness.light);
    expect(tester.getSize(find.byKey(KkTile.faceKey)), const Size(104, 88));
    final face = tester.widget<DecoratedBox>(find.byKey(KkTile.faceKey));
    final decoration = face.decoration as BoxDecoration;
    expect(decoration.color, tone.bg);
    expect(decoration.borderRadius, BorderRadius.circular(20));
    final initial = tester.widget<Text>(find.text('B'));
    expect(initial.style?.fontSize, 34);
    expect(initial.style?.fontWeight, FontWeight.w800);
    await tester.tap(find.byType(KkTile));
    expect(taps, 1);
  });

  testWidgets('uzun ad taşmaz, üç noktayla biter', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        _host(
          KkTile(
            id: _id,
            name: 'Çok uzun bir kayıt adı ki karoya kesinlikle sığmaz',
            subtitle: 'furkan.uzun.kullanici.adi@posta.example',
            onTap: () {},
          ),
          textScale: scale,
        ),
      );
      expect(tester.takeException(), isNull, reason: '$scale');
      expect(tester.getSize(find.byType(KkTile)).width, 104);
    }
  });

  testWidgets('ekran okuyucu adı ve alt satırı tek düğme olarak okur', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(KkTile(id: _id, name: 'Banka', subtitle: 'furkan', onTap: () {})),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Banka\nfurkan')),
      isSemantics(
        label: 'Banka\nfurkan',
        isButton: true,
        hasTapAction: true,
        isFocusable: true,
      ),
    );
    handle.dispose();
  });
}
