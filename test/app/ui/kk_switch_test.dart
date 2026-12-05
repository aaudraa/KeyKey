import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/app/ui/kk_switch.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

Widget _host(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('tr'),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('KkSwitch', () {
    // Windows'un ToggleSwitch'i (resources/docs/windows-gorunumu.md).
    testWidgets('Windows: 40×20; kapalıyken boş iz ve çizgi, açıkken vurgu', (
      tester,
    ) async {
      final glass = AppTheme.fluentLight.extension<KkGlass>()!;
      BoxDecoration track() =>
          tester
                  .widget<AnimatedContainer>(find.byKey(KkSwitch.trackKey))
                  .decoration!
              as BoxDecoration;
      await tester.pumpWidget(
        _host(
          KkSwitch(value: false, onChanged: (_) {}),
          theme: AppTheme.fluentLight,
        ),
      );
      expect(tester.getSize(find.byKey(KkSwitch.trackKey)), const Size(40, 20));
      expect(track().color, Colors.transparent);
      expect(track().border, isNotNull);
      await tester.pumpWidget(
        _host(
          KkSwitch(value: true, onChanged: (_) {}),
          theme: AppTheme.fluentLight,
        ),
      );
      await tester.pumpAndSettle();
      expect(track().color, glass.brand);
    });

    testWidgets('52×32 görünür, en az 48 dokunulur', (tester) async {
      await tester.pumpWidget(_host(KkSwitch(value: true, onChanged: (_) {})));
      expect(tester.getSize(find.byType(KkSwitch)), const Size(52, 48));
      expect(tester.getSize(find.byKey(KkSwitch.trackKey)), const Size(52, 32));
    });

    testWidgets('dokununca değer çevrilir, açıkken iz yazı renginde', (
      tester,
    ) async {
      bool? got;
      await tester.pumpWidget(
        _host(KkSwitch(value: true, onChanged: (v) => got = v)),
      );
      final track = tester.widget<AnimatedContainer>(
        find.byKey(KkSwitch.trackKey),
      );
      expect(
        (track.decoration! as BoxDecoration).color,
        AppTheme.light.colorScheme.onSurface,
      );
      await tester.tap(find.byType(KkSwitch));
      expect(got, isFalse);
    });

    testWidgets('etkisizken dokunuş yok, ekran okuyucu etkisiz okur', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const KkSwitch(value: false, onChanged: null)),
      );
      await tester.tap(find.byType(KkSwitch));
      final semantics = tester.getSemantics(find.byType(KkSwitch));
      expect(
        semantics,
        matchesSemantics(hasToggledState: true, hasEnabledState: true),
      );
      handle.dispose();
    });
  });

  group('KkSwitchTile', () {
    // Windows'ta düğme bayrağı anahtar rolünü ezer; Ekran Okuyucusu satırı
    // "düğme" diye okuyup açık/kapalı demiyordu.
    testWidgets('satır ekran okuyucuya düğme değil anahtar olarak gider', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          KkSwitchTile(
            title: const Text('Parmak iziyle aç'),
            value: true,
            onChanged: (_) {},
          ),
        ),
      );
      final node = tester.getSemantics(find.text('Parmak iziyle aç'));
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isToggled, isNot(ui.Tristate.none));
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.label, contains('Parmak iziyle aç'));
      handle.dispose();
    });

    testWidgets('satıra dokunmak değeri çevirir', (tester) async {
      var value = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => KkSwitchTile(
              title: const Text('Parmak iziyle aç'),
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Parmak iziyle aç'));
      await tester.pump();
      expect(value, isTrue);
      expect(
        tester.widget<KkSwitchTile>(find.byType(KkSwitchTile)).value,
        isTrue,
      );
    });

    testWidgets('(i) anahtarın solunda; dokunmak pencere açar, değeri '
        'değiştirmez', (tester) async {
      var changed = false;
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          KkSwitchTile(
            title: const Text('Parmak iziyle aç'),
            value: false,
            onChanged: (_) => changed = true,
            infoTitle: 'Parmak izi',
            info: 'Kasayı parmak izinle açarsın.',
          ),
        ),
      );
      final info = find.byType(KkInfoButton);
      expect(
        tester.getTopLeft(info).dx,
        lessThan(tester.getTopLeft(find.byType(KkSwitch)).dx),
      );
      expect(
        find.descendant(of: info, matching: find.byTooltip('Açıklama')),
        findsOneWidget,
      );
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(changed, isFalse);
      expect(find.text('Kasayı parmak izinle açarsın.'), findsOneWidget);
      handle.dispose();
    });
  });
}
