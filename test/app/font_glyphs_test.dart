import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';

/// Figtree uygulamaya gömülü ve Türkçe harfleri kendi çiziyor (tasarım
/// belgesi, "Yazı").
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const weights = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'];

  setUpAll(() async {
    final loader = FontLoader('Figtree');
    for (final weight in weights) {
      loader.addFont(
        rootBundle.load('resources/assets/fonts/Figtree-$weight.ttf'),
      );
    }
    await loader.load();
  });

  double widthOf(String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(fontFamily: 'Figtree', fontSize: 40),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  test('beş ağırlık da pakette', () async {
    for (final weight in weights) {
      final data = await rootBundle.load(
        'resources/assets/fonts/Figtree-$weight.ttf',
      );
      expect(data.lengthInBytes, greaterThan(10000), reason: weight);
    }
  });

  test('Türkçe harflerin her biri kendi glifiyle çizilir', () {
    // İşaretli harf, işaretsiz harfle yaklaşık aynı genişlikte; eksik olsaydı
    // yazı tipinin "eksik glif" kutusunun genişliğini alırdı. Temel harfler
    // birbirinden farklı genişlikte, yani gerçekten Figtree çiziyor.
    const pairs = {
      'ğ': 'g',
      'ş': 's',
      'ç': 'c',
      'ö': 'o',
      'ü': 'u',
      'İ': 'I',
      'Ğ': 'G',
      'Ş': 'S',
      'Ç': 'C',
      'Ö': 'O',
      'Ü': 'U',
    };
    for (final MapEntry(key: turkish, value: base) in pairs.entries) {
      expect(widthOf(turkish), closeTo(widthOf(base), 1), reason: turkish);
    }
    expect(pairs.values.map(widthOf).toSet().length, greaterThan(5));
    final dotless = widthOf('ı');
    expect(dotless, greaterThan(0));
    expect(dotless, isNot(widthOf('￿')));
    expect(dotless, lessThan(widthOf('m')));
  });

  test('temanın yazı tipi Figtree', () {
    expect(AppTheme.light.textTheme.bodyMedium?.fontFamily, 'Figtree');
    expect(AppTheme.dark.textTheme.titleLarge?.fontFamily, 'Figtree');
  });
}
