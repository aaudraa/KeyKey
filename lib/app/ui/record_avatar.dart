import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/core/platform/app_packages.dart';
import 'package:keykey/features/vault/data/login_content.dart';

/// Kaydın baş harfi: kırpılmış adın ilk karakter kümesi (emoji yarım
/// kalmaz), büyük harf. Ad boşsa `?`.
String avatarInitial(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.characters.first.toUpperCase();
}

/// Kaydın solundaki simge. Kayıt telefondaki bir uygulamaya bağlıysa o
/// uygulamanın kendi renkli simgesi, kutusuz (Android'den o an okunur,
/// diske yazılmaz); değilse kaydın renginde yuvarlak köşeli kutucukta baş
/// harf (tasarım belgesi, "Renkler"). Renk kimlikten gelir; kimliği
/// olmayan (henüz kaydedilmemiş) kayıt nötr kutucukta durur. Süstür;
/// ekran okuyucu okumaz.
class RecordAvatar extends ConsumerWidget {
  const new({
    required this.login,
    required this.name,
    this.id,
    this.size = KkMetrics.avatar,
    this.icon,
    super.key,
  });

  final LoginContent? login;
  final String name;

  /// Kaydın kimliği; rengi buradan seçilir.
  final Uint8List? id;
  final double size;

  /// Baş harf yerine kutucukta gösterilen simge (kart, not).
  final IconData? icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final login = this.login;
    final packageName = (login == null || login.apps.isEmpty)
        ? null
        : login.apps.first.packageName;
    // Önce telefondaki güncel simge; yoksa (masaüstü, uygulama kaldırılmış)
    // kayıtla taşınan simge.
    final appIcon =
        (packageName == null
            ? null
            : ref.watch(appIconProvider(packageName)).value) ??
        login?.apps.map((app) => app.icon).nonNulls.firstOrNull;

    final Widget child;
    if (appIcon != null) {
      child = Image.memory(
        appIcon,
        width: size,
        height: size,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      );
    } else {
      final id = this.id;
      final theme = Theme.of(context);
      final (bg, fg) = id == null
          ? (KkGlass.of(context).surface2, theme.colorScheme.onSurface)
          : switch (itemToneOf(itemColorFor(id), theme.brightness)) {
              final tone => (tone.bg, tone.fg),
            };
      child = DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.all(
            Radius.circular(size * KkMetrics.avatarRadius / KkMetrics.avatar),
          ),
        ),
        child: Center(
          child: icon != null
              ? Icon(icon, color: fg, size: size * 0.5)
              : Text(
                  avatarInitial(name),
                  maxLines: 1,
                  // Kutu sabit boyda; büyük yazıda harf kutudan taşmasın.
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: fg,
                    fontSize: size * 19 / KkMetrics.avatar,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
        ),
      );
    }
    return ExcludeSemantics(
      child: SizedBox.square(dimension: size, child: child),
    );
  }
}
