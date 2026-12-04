import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Cam (bulanıklık) yalnızca alt menüde ve + panelinde (tasarım belgesi,
/// "Renkler"). `BackdropFilter` yalnızca bu dosyalarda geçer.
void main() {
  test('BackdropFilter yalnızca izinli dosyalarda', () {
    const allowed = {
      'lib/app/ui/kk_glass.dart',
      'lib/app/ui/glass_nav_bar.dart',
      'lib/app/ui/add_panel.dart',
    };
    final offenders = <String>[
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.readAsStringSync().contains('BackdropFilter'))
          file.path.replaceAll(r'\', '/'),
    ]..removeWhere(allowed.contains);
    expect(offenders, isEmpty);
  });
}
