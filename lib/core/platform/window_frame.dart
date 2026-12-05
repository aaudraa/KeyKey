import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Windows penceresinin başlık çubuğu. Tasarım:
/// `resources/docs/windows-gorunumu.md`, "Pencere".
abstract interface class WindowFrame {
  /// Başlık çubuğu [caption] rengine, yazısı [text] rengine boyanır;
  /// [dark] ise çerçeve koyu.
  Future<void> setColors({
    required Color caption,
    required Color text,
    required bool dark,
  });
}

/// Çerçeve yok; Android ve testler.
final class NoWindowFrame implements WindowFrame {
  const new();

  @override
  Future<void> setColors({
    required Color caption,
    required Color text,
    required bool dark,
  }) async {}
}

/// C++ çalıştırıcısına (`window_protection.cpp`) iletir.
final class PigeonWindowFrame implements WindowFrame {
  new([WindowApi? api]) : _api = api ?? WindowApi();

  final WindowApi _api;

  @override
  Future<void> setColors({
    required Color caption,
    required Color text,
    required bool dark,
  }) async {
    try {
      await _api.setFrameColors(caption.toARGB32(), text.toARGB32(), dark);
    } on Object {
      // Renk süs: Windows 10'da ya da hata olursa sistem çubuğu kalır.
    }
  }
}

/// `bootstrap` Windows'ta doldurur.
final windowFrameProvider = Provider<WindowFrame>(
  (ref) => const NoWindowFrame(),
);
