import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';

/// Durum kartının tonu: iyi (yeşil), dikkat (sarı), kötü (kırmızı).
enum KkTone { good, warn, bad }

/// Ekranın durum kartı: yüzeyin üstünde durum renginden hafif bir degrade,
/// solda renkli dairede simge, başlık ve soluk satır; isteğe bağlı sayı,
/// ilerleme çubuğu ya da tek bir düğme (tasarım belgesi, "Durum kartı").
class KkStatusCard extends StatelessWidget {
  const new({
    required this.tone,
    required this.icon,
    required this.title,
    this.subtitle,
    this.details = const [],
    this.trailing,
    this.progress,
    this.action,
    this.onTap,
    this.onClose,
    this.closeLabel,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
    super.key,
  });

  /// Kartın kutusu (testler için).
  static const Key surfaceKey = ValueKey('kk-status-card-surface');

  final KkTone tone;
  final IconData icon;
  final String title;
  final String? subtitle;

  /// Alt satırın altındaki öteki soluk satırlar (ör. senkron ve yedek).
  final List<String> details;
  final Widget? trailing;

  /// 0..1; dışı sınırlanır.
  final double? progress;
  final Widget? action;
  final VoidCallback? onTap;
  final VoidCallback? onClose;
  final String? closeLabel;
  final EdgeInsetsGeometry margin;

  /// Tonun rengi.
  static Color colorOf(BuildContext context, KkTone tone) {
    final glass = KkGlass.of(context);
    return switch (tone) {
      KkTone.good => glass.good,
      KkTone.warn => glass.warn,
      KkTone.bad => Theme.of(context).colorScheme.error,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = KkGlass.of(context);
    final color = colorOf(context, tone);
    const radius = BorderRadius.all(Radius.circular(KkMetrics.cardRadius));
    final subtitle = this.subtitle;
    final progress = this.progress;
    final onClose = this.onClose;

    final content = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 44,
                    child: Icon(icon, color: color, size: 22),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    for (final line in [?subtitle, ...details])
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          line,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 13.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (onClose != null)
                IconButton(
                  tooltip: closeLabel,
                  onPressed: onClose,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(3)),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 6,
                color: color,
                backgroundColor: glass.surface2,
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 14),
            Align(alignment: AlignmentDirectional.centerStart, child: action),
          ],
        ],
      ),
    );

    return Padding(
      padding: margin,
      child: DecoratedBox(
        key: surfaceKey,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: glass.fill,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(color.withValues(alpha: 0.12), glass.fill),
              glass.fill,
            ],
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: onTap == null
              ? content
              : InkWell(borderRadius: radius, onTap: onTap, child: content),
        ),
      ),
    );
  }
}
