import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Kayıt renkleri (tasarım belgesi, "Renkler"). Her kaydın rengi
/// kimliğinden kararlı biçimde seçilir; adı değişse de aynı kalır.
enum KkItemColor { peach, blue, green, purple, pink, teal, yellow, red }

/// Bir kayıt renginin bir temadaki tonları.
final class KkItemTone {
  const new({
    required this.bg,
    required this.fg,
    required this.faceStart,
    required this.faceEnd,
    required this.glow,
  });

  /// Kutucuk avatarın zemini.
  final Color bg;

  /// Kutucuktaki baş harf.
  final Color fg;

  /// Kart yüzünün degradesi; üstünde beyaz yazı 4.5:1'i geçer.
  final Color faceStart;
  final Color faceEnd;

  /// Kayıt ayrıntısının tepesindeki ışık.
  final Color glow;
}

/// Kimliğin baytlarından FNV-1a (32 bit) ile renk.
KkItemColor itemColorFor(Uint8List id) {
  var hash = 0x811C9DC5;
  for (final byte in id) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return KkItemColor.values[hash % KkItemColor.values.length];
}

KkItemTone itemToneOf(KkItemColor color, Brightness brightness) {
  final (dark, light, faceStart, faceEnd, darkGlow, lightGlow) =
      _table[color.index];
  final isDark = brightness == Brightness.dark;
  return KkItemTone(
    bg: isDark ? dark.$1 : light.$1,
    fg: isDark ? dark.$2 : light.$2,
    faceStart: faceStart,
    faceEnd: faceEnd,
    glow: isDark ? darkGlow : lightGlow,
  );
}

typedef _Pair = (Color, Color);

/// Kutucuk (koyu, açık), kart yüzü ve ışık (koyu, açık). Kart yüzünün
/// açık ucu beyaz yazı 4.5:1'i geçecek kadar koyu; sarı bronza yaklaşır.
const List<(_Pair, _Pair, Color, Color, Color, Color)> _table = [
  (
    (Color(0xFF3A2418), Color(0xFFFFB38A)),
    (Color(0xFFFFE4D4), Color(0xFF8A3A10)),
    Color(0xFF7A3412),
    Color(0xFFB5501C),
    Color.fromRGBO(255, 160, 110, 0.30),
    Color.fromRGBO(230, 110, 50, 0.18),
  ),
  (
    (Color(0xFF1B2A3F), Color(0xFF9CC3FF)),
    (Color(0xFFDCE8FF), Color(0xFF1D4E9E)),
    Color(0xFF22409E),
    Color(0xFF3D6AD6),
    Color.fromRGBO(120, 170, 255, 0.30),
    Color.fromRGBO(60, 120, 230, 0.18),
  ),
  (
    (Color(0xFF1C3326), Color(0xFF8EDDA6)),
    (Color(0xFFD9F2E1), Color(0xFF1E6B39)),
    Color(0xFF145A33),
    Color(0xFF1F7F49),
    Color.fromRGBO(110, 220, 150, 0.26),
    Color.fromRGBO(40, 150, 80, 0.18),
  ),
  (
    (Color(0xFF2D2342), Color(0xFFC7A8FF)),
    (Color(0xFFEBE0FF), Color(0xFF5B3A9E)),
    Color(0xFF3F2785),
    Color(0xFF6A48C8),
    Color.fromRGBO(170, 130, 255, 0.30),
    Color.fromRGBO(110, 70, 210, 0.18),
  ),
  (
    (Color(0xFF3A1F2C), Color(0xFFFFA8C9)),
    (Color(0xFFFFE0EC), Color(0xFF9C2A5A)),
    Color(0xFF7A1F4A),
    Color(0xFFB03A6E),
    Color.fromRGBO(255, 130, 180, 0.28),
    Color.fromRGBO(210, 60, 120, 0.18),
  ),
  (
    (Color(0xFF183236), Color(0xFF8FE0E6)),
    (Color(0xFFD6F2F4), Color(0xFF146A70)),
    Color(0xFF0F4F55),
    Color(0xFF17767D),
    Color.fromRGBO(110, 215, 225, 0.26),
    Color.fromRGBO(30, 140, 150, 0.18),
  ),
  (
    (Color(0xFF36301A), Color(0xFFFFE08A)),
    (Color(0xFFFFF1C7), Color(0xFF7A5A00)),
    Color(0xFF5E4706),
    Color(0xFF86650A),
    Color.fromRGBO(255, 210, 100, 0.24),
    Color.fromRGBO(190, 140, 0, 0.18),
  ),
  (
    (Color(0xFF3B1E1E), Color(0xFFFFA3A3)),
    (Color(0xFFFFE0E0), Color(0xFFA12A2A)),
    Color(0xFF7A1E1E),
    Color(0xFFB03030),
    Color.fromRGBO(255, 120, 120, 0.28),
    Color.fromRGBO(210, 50, 50, 0.18),
  ),
];
