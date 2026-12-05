import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_metrics.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_pressable.dart';
import 'package:keykey/app/ui/record_avatar.dart';

/// Yatay listelerdeki kayıt karosu (son kullanılanlar, favoriler): 104×88,
/// köşe 20, kaydın renginde; ortada baş harf ya da [icon]. Altında ad ve
/// soluk alt satır, ikisi de tek satır (tasarım belgesi, "Karo").
class KkTile extends StatelessWidget {
  const new({
    required this.id,
    required this.name,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.image,
    super.key,
  });

  static const double width = 104;
  static const double faceHeight = 88;

  /// Renkli yüz (testler için).
  static const Key faceKey = ValueKey('kk-tile-face');

  final Uint8List id;
  final String name;
  final String? subtitle;
  final VoidCallback onTap;

  /// Baş harf yerine gösterilen simge (kart, not).
  final IconData? icon;

  /// Baş harf yerine gösterilen uygulama simgesi.
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = itemToneOf(itemColorFor(id), theme.brightness);
    final subtitle = this.subtitle;
    final Widget mark;
    if (image != null) {
      mark = SizedBox.square(dimension: 44, child: image);
    } else if (icon != null) {
      mark = Icon(icon, color: tone.fg, size: 32);
    } else {
      mark = Text(
        avatarInitial(name),
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: tone.fg,
          fontSize: 34,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      );
    }
    return SizedBox(
      width: width,
      child: FocusableActionDetector(
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onTap();
              return null;
            },
          ),
        },
        child: Semantics(
          button: true,
          label: subtitle == null ? name : '$name\n$subtitle',
          onTap: onTap,
          excludeSemantics: true,
          child: KkPressable(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DecoratedBox(
                    key: faceKey,
                    decoration: BoxDecoration(
                      color: tone.bg,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(KkMetrics.tileRadius),
                      ),
                    ),
                    child: SizedBox(
                      width: width,
                      height: faceHeight,
                      child: Center(child: mark),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
