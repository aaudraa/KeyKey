import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';

/// Boş durum: ortada 64'lük dairede simge, altında başlık (20/700), soluk
/// açıklama ve tek bir ana düğme (tasarım belgesi, "Boş durum").
class KkEmptyState extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    this.body,
    this.action,
    super.key,
  });

  /// Daire (testler için).
  static const Key circleKey = ValueKey('kk-empty-state-circle');

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = this.body;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                key: circleKey,
                decoration: BoxDecoration(
                  color: KkGlass.of(context).surface2,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(
                  dimension: 64,
                  child: Icon(
                    icon,
                    size: 30,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: KkMetrics.sectionTitle,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}
