import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ekranların üstünde yan yana çip sırası yok (proje sahibi, 2026-12-04:
/// "üstte hap butonlar asla istemiyorum"). Süzme ve seçme ⋮ menüsünde ya da
/// tek parça segment denetiminde.
void main() {
  test('lib/ içinde FilterChip, ChoiceChip ve InputChip yok', () {
    final banned = RegExp(r'\b(FilterChip|ChoiceChip|InputChip)\(');
    final offenders = <String>[
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.contains('generated') &&
            banned.hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });
}
