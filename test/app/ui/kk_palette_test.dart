import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/ui/kk_palette.dart';

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('itemColorFor', () {
    test('aynı kimliğe hep aynı renk', () {
      final id = Uint8List.fromList(List.generate(16, (i) => i * 7));
      final copy = Uint8List.fromList(id);
      expect(itemColorFor(id), itemColorFor(copy));
    });

    test('sekiz rengin hepsi kullanılır', () {
      final random = math.Random(4);
      final seen = <KkItemColor>{};
      for (var i = 0; i < 1000; i++) {
        seen.add(
          itemColorFor(
            Uint8List.fromList(List.generate(16, (_) => random.nextInt(256))),
          ),
        );
      }
      expect(seen, KkItemColor.values.toSet());
    });

    test('FNV-1a ile seçilir (sabit örnek)', () {
      // FNV-1a 32 bit, boş girdi: 0x811C9DC5 → % 8 = 5.
      expect(itemColorFor(Uint8List(0)), KkItemColor.values[0x811C9DC5 % 8]);
    });
  });

  for (final brightness in Brightness.values) {
    group(brightness.name, () {
      for (final color in KkItemColor.values) {
        test('${color.name}: harf kutucukta okunur', () {
          final tone = itemToneOf(color, brightness);
          expect(_contrast(tone.fg, tone.bg), greaterThanOrEqualTo(4.5));
        });

        test('${color.name}: kart yüzünde beyaz yazı okunur', () {
          final tone = itemToneOf(color, brightness);
          for (final end in [tone.faceStart, tone.faceEnd]) {
            expect(
              _contrast(Colors.white, end),
              greaterThanOrEqualTo(4.5),
              reason: '$end',
            );
          }
        });

        test('${color.name}: ışık yarı saydam', () {
          final glow = itemToneOf(color, brightness).glow;
          expect(glow.a, inInclusiveRange(0.1, 0.35));
        });
      }
    });
  }

  test('belgedeki örnek değerler', () {
    final blueDark = itemToneOf(KkItemColor.blue, Brightness.dark);
    expect(blueDark.bg, const Color(0xFF1B2A3F));
    expect(blueDark.fg, const Color(0xFF9CC3FF));
    expect(blueDark.glow, const Color.fromRGBO(120, 170, 255, 0.30));
    final blueLight = itemToneOf(KkItemColor.blue, Brightness.light);
    expect(blueLight.bg, const Color(0xFFDCE8FF));
    expect(blueLight.fg, const Color(0xFF1D4E9E));
    expect(blueLight.glow, const Color.fromRGBO(60, 120, 230, 0.18));
    expect(blueLight.faceStart, const Color(0xFF22409E));
  });
}
