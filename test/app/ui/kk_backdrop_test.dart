import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_ambient.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_motion.dart';

double _luminance(int r, int g, int b) {
  double channel(int v) {
    final c = v / 255;
    return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4) * 1.0;
  }

  return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b);
}

double _colorLuminance(Color c) =>
    _luminance((c.r * 255).round(), (c.g * 255).round(), (c.b * 255).round());

Widget _host(
  ThemeData theme,
  Widget child, {
  bool disableAnimations = false,
  bool ambient = false,
}) {
  return MaterialApp(
    theme: theme,
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 800),
        disableAnimations: disableAnimations,
      ),
      child: KkAmbient(enabled: ambient, child: child),
    ),
  );
}

Future<ByteData> _pixels(WidgetTester tester, GlobalKey key) async {
  final bytes = await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return bytes!;
}

double _lumAt(ByteData bytes, int width, int x, int y) {
  final i = (y * width + x) * 4;
  return _luminance(
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

void main() {
  for (final (name, theme) in [
    ('açık', AppTheme.light),
    ('koyu', AppTheme.dark),
  ]) {
    testWidgets('$name temada ışıksız zemin düz renk', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        _host(theme, RepaintBoundary(key: key, child: const KkBackdrop())),
      );
      final want = _colorLuminance(theme.extension<KkGlass>()!.ground);
      final bytes = await _pixels(tester, key);
      for (final (x, y) in [(180, 10), (10, 400), (350, 790)]) {
        expect(_lumAt(bytes, 360, x, y), closeTo(want, 0.003));
      }
    });

    testWidgets('$name temada tepede sıcak ışık, aşağısı düz zemin', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final glass = theme.extension<KkGlass>()!;
      final key = GlobalKey();
      await tester.pumpWidget(
        _host(
          theme,
          RepaintBoundary(
            key: key,
            child: KkBackdrop(glow: glass.glow),
          ),
        ),
      );
      final ground = _colorLuminance(glass.ground);
      final bytes = await _pixels(tester, key);
      const i = (20 * 360 + 180) * 4;
      // Tepede turunculaşır: kırmızı yeşilden belirgin fazla.
      expect(bytes.getUint8(i) - bytes.getUint8(i + 1), greaterThan(4));
      expect(_lumAt(bytes, 360, 180, 700), closeTo(ground, 0.003));
    });
  }

  testWidgets('zemin hareket etmez, kare istemez', (tester) async {
    await tester.pumpWidget(
      _host(
        AppTheme.light,
        const KkBackdrop(glow: Colors.orange),
        ambient: true,
      ),
    );
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  // Proje sahibi (2026-12-05): YouTube'daki gibi ışık içerikle birlikte
  // kayar; kaydırınca üstteki sabit şerit zeminle aynı renk olur, en üste
  // dönünce ışık geri gelir.
  testWidgets('ışık içerikle kayar, en üste dönünce geri gelir', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final glass = AppTheme.light.extension<KkGlass>()!;
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        AppTheme.light,
        RepaintBoundary(
          key: key,
          child: KkScaffold(
            glow: glass.glow,
            body: ListView(children: const [SizedBox(height: 3000)]),
          ),
        ),
      ),
    );
    final ground = _colorLuminance(glass.ground);
    bool warmAtTop(ByteData bytes) {
      const i = (20 * 360 + 180) * 4;
      return bytes.getUint8(i) - bytes.getUint8(i + 1) > 4;
    }

    expect(warmAtTop(await _pixels(tester, key)), isTrue);

    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    final scrolled = await _pixels(tester, key);
    expect(warmAtTop(scrolled), isFalse);
    expect(_lumAt(scrolled, 360, 180, 20), closeTo(ground, 0.003));

    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(warmAtTop(await _pixels(tester, key)), isTrue);
  });

  testWidgets('KkScaffold ışığı zemine iletir', (tester) async {
    await tester.pumpWidget(
      _host(
        AppTheme.dark,
        const KkScaffold(glow: Colors.orange, body: SizedBox.expand()),
      ),
    );
    expect(
      tester.widget<KkBackdrop>(find.byType(KkBackdrop)).glow,
      Colors.orange,
    );
  });

  testWidgets("KkScaffold zemini çizer ve kendi Scaffold'u saydam", (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(AppTheme.light, const KkScaffold(body: Text('içerik'))),
    );
    expect(find.byType(KkBackdrop), findsOneWidget);
    expect(find.text('içerik'), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor?.a ?? 0, 0);
  });

  group('GlassSurface', () {
    testWidgets('bulanıklık istenmezse BackdropFilter yok', (tester) async {
      await tester.pumpWidget(
        _host(AppTheme.light, const GlassSurface(child: Text('kart'))),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('kart'), findsOneWidget);
    });

    testWidgets('bulanıklık istenirse BackdropFilter var', (tester) async {
      await tester.pumpWidget(
        _host(
          AppTheme.light,
          const GlassSurface(blur: true, strong: true, child: Text('menü')),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
    });
  });

  group('KkMotion', () {
    testWidgets('animasyonlar kapalıyken süre sıfır', (tester) async {
      late Duration on;
      late Duration off;
      await tester.pumpWidget(
        _host(
          AppTheme.light,
          Builder(
            builder: (context) {
              on = KkMotion.of(context, KkMotion.base);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        _host(
          AppTheme.light,
          Builder(
            builder: (context) {
              off = KkMotion.of(context, KkMotion.base);
              return const SizedBox();
            },
          ),
          disableAnimations: true,
        ),
      );
      expect(on, const Duration(milliseconds: 250));
      expect(off, Duration.zero);
    });
  });
}
