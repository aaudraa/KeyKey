import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';

/// Satırların durduğu grup kutusu: yüzey renginde, köşesi 24. Satırlar
/// arasında, avatarın sağından başlayan ince ayraç (tasarım belgesi, "Kayıt
/// satırı ve grup kutusu"). İçindeki `KkCard`'lar kendi kutularını çizmez.
class KkGroup extends StatelessWidget {
  const new({
    required this.children,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
    this.dividerIndent = defaultIndent,
    super.key,
  });

  /// Kutunun kendisi (testler için).
  static const Key surfaceKey = ValueKey('kk-group-surface');

  final List<Widget> children;
  final EdgeInsetsGeometry margin;

  /// Ayracın soldan boşluğu: 16 kenar + 44 avatar + 12 ara.
  final double dividerIndent;

  /// Ayracın varsayılan boşluğu: 16 kenar + 44 avatar + 12 ara.
  static const double defaultIndent = 72;

  /// [child] satırları grup kutusundaymış gibi çizilir (kutuyu başkası,
  /// örneğin gruplu bir liste çiziyor).
  static Widget scope({required Widget child}) => _KkGroupScope(child: child);

  /// [context] bir grup kutusunun içinde mi?
  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_KkGroupScope>() != null;

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    final radius = BorderRadius.circular(glass.cardRadius);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        key: surfaceKey,
        decoration: BoxDecoration(
          color: glass.fill,
          borderRadius: radius,
          // Windows'un kartı: ince çizgi.
          border: glass.fluent ? Border.all(color: glass.border) : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            type: MaterialType.transparency,
            child: _KkGroupScope(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) Divider(height: 1, indent: dividerIndent),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KkGroupScope extends InheritedWidget {
  const new({required super.child});

  @override
  bool updateShouldNotify(_KkGroupScope old) => false;
}

/// Bölüm başlığı: 20/26, w700; yanında soluk sayı. [onMore] verilirse
/// sağda "›" durur, satırın tamamı dokunulur ve [moreLabel] ile okunur.
class KkSectionHeader extends StatelessWidget {
  const new({
    required this.title,
    this.count,
    this.onMore,
    this.moreLabel,
    super.key,
  });

  final String title;
  final int? count;
  final VoidCallback? onMore;
  final String? moreLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleLarge?.copyWith(
      fontSize: KkMetrics.sectionTitle,
      height: 26 / KkMetrics.sectionTitle,
      fontWeight: FontWeight.w700,
      color: theme.colorScheme.onSurface,
    );
    final row = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 12, 8),
      child: Row(
        children: [
          // Başlık ve sayı kalan genişliği alır; "›" hep sağ kenarda.
          // (Flexible ile Spacer boş alanı paylaşınca "›" ortaya kayıyordu.)
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    '$count',
                    style: style?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (this.onMore != null)
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
    final onMore = this.onMore;
    if (onMore == null) return Semantics(header: true, child: row);
    return Semantics(
      button: true,
      header: true,
      label: moreLabel,
      child: InkWell(
        onTap: onMore,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: KkMetrics.minTouch),
          child: row,
        ),
      ),
    );
  }
}
