import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_status_card.dart';

Widget _host(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? AppTheme.dark,
  home: Scaffold(body: ListView(children: [child])),
);

void main() {
  for (final (tone, pick) in [
    (KkTone.good, (KkGlass g, ColorScheme s) => g.good),
    (KkTone.warn, (KkGlass g, ColorScheme s) => g.warn),
    (KkTone.bad, (KkGlass g, ColorScheme s) => s.error),
  ]) {
    testWidgets('${tone.name}: simge dairesi durum renginde', (tester) async {
      await tester.pumpWidget(
        _host(
          KkStatusCard(
            tone: tone,
            icon: Icons.shield_outlined,
            title: 'Kasa sağlığı iyi',
            subtitle: '12 parolanın 11i güçlü',
          ),
        ),
      );
      final theme = AppTheme.dark;
      final color = pick(theme.extension<KkGlass>()!, theme.colorScheme);
      final icon = tester.widget<Icon>(find.byIcon(Icons.shield_outlined));
      expect(icon.color, color);
      final title = tester.widget<Text>(find.text('Kasa sağlığı iyi'));
      expect(title.style?.fontWeight, FontWeight.w700);
    });
  }

  testWidgets('ilerleme 0..1 dışına çıkmaz', (tester) async {
    await tester.pumpWidget(
      _host(
        const KkStatusCard(
          tone: KkTone.good,
          icon: Icons.shield_outlined,
          title: 'Kasa',
          progress: 1.7,
        ),
      ),
    );
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 1);
  });

  testWidgets('dokunulabilir kart düğme olarak okunur, kapatma düğmesi var', (
    tester,
  ) async {
    var taps = 0;
    var closed = 0;
    await tester.pumpWidget(
      _host(
        KkStatusCard(
          tone: KkTone.warn,
          icon: Icons.backup_outlined,
          title: 'Henüz yedek almadın',
          onTap: () => taps++,
          onClose: () => closed++,
          closeLabel: 'Kapat',
        ),
      ),
    );
    await tester.tap(find.text('Henüz yedek almadın'));
    await tester.tap(find.byTooltip('Kapat'));
    expect((taps, closed), (1, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('köşe 24, büyük yazıda taşmaz', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: ListView(
              children: [
                KkStatusCard(
                  tone: KkTone.bad,
                  icon: Icons.error_outline,
                  title: 'Okunamayan kayıtlar var, çok uzun bir başlık',
                  subtitle: 'Uzun bir açıklama satırı burada duruyor',
                  action: FilledButton(
                    onPressed: () {},
                    child: const Text('Göster'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final box = tester.widget<DecoratedBox>(
      find.byKey(KkStatusCard.surfaceKey),
    );
    expect(
      (box.decoration as BoxDecoration).borderRadius,
      BorderRadius.circular(24),
    );
  });
}
