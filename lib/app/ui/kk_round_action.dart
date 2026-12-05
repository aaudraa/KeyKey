import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_pressable.dart';

/// Kayıt ayrıntısındaki yuvarlak eylem: 52'lik daire (yüzey 2), içinde 22'lik
/// simge, altında ad (12.5/600). Toplam genişlik 72 (tasarım belgesi,
/// "Yuvarlak eylem düğmesi"). [selected] verilirse açılıp kapanan düğmedir.
///
/// Windows görünümünde ([KkGlass.fluent]) komut çubuğunun 32 piksellik,
/// yalnızca simgeli düğmesi; ad ipucunda (`resources/docs/windows-gorunumu.md`).
class KkRoundAction extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected,
    super.key,
  });

  /// Daire (testler için).
  static const Key circleKey = ValueKey('kk-round-action-circle');

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = KkGlass.of(context);
    final enabled = onPressed != null;
    final ink = theme.colorScheme.onSurface.withValues(
      alpha: enabled ? 1 : 0.38,
    );
    if (glass.fluent) {
      return Semantics(
        button: true,
        enabled: enabled,
        toggled: selected,
        label: label,
        onTap: onPressed,
        excludeSemantics: true,
        child: IconButton.outlined(
          onPressed: onPressed,
          tooltip: label,
          icon: Icon(icon, size: 16),
          isSelected: selected,
          style: IconButton.styleFrom(
            fixedSize: const Size.square(32),
            minimumSize: const Size.square(32),
            padding: EdgeInsets.zero,
            foregroundColor: ink,
            side: BorderSide(color: glass.border),
            backgroundColor: selected ?? false ? glass.surface2 : null,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(4)),
            ),
          ),
        ),
      );
    }
    return SizedBox(
      width: 72,
      child: Semantics(
        button: true,
        enabled: enabled,
        toggled: selected,
        label: label,
        onTap: onPressed,
        excludeSemantics: true,
        child: KkPressable(
          pressedScale: KkPressable.smallScale,
          child: InkResponse(
            onTap: onPressed,
            radius: 36,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  key: circleKey,
                  decoration: BoxDecoration(
                    color: glass.surface2,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 52,
                    child: Icon(icon, size: 22, color: ink),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
