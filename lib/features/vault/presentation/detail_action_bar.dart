import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_pressable.dart';
import 'package:keykey/app/ui/kk_split_view.dart';

/// Kayıt ayrıntısının altında sabit duran eylem çubuğu: ikincil düğme
/// solda, ana düğme sağda ve daha geniş; arkasında zemine doğru bir geçiş
/// (tasarım belgesi, "Kayıt ayrıntısı"). Telefonda ayrıntı menünün üstünü
/// örter, çubuk ekranın altına oturur; menü görünürken (masaüstünün dar
/// penceresi) menünün üstünde durur.
///
/// Windows görünümünde ([KkGlass.fluent]) çubuk çizilmez; düğmeleri
/// [commands] ile ayrıntının komut satırına (`DetailRoundActions`) girer.
class DetailActionBar extends StatelessWidget {
  const new({
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.primarySemantics,
    this.secondarySemantics,
    super.key,
  });

  /// Çubuğun düğme satırının boyu (düğme 56).
  static const double height = 56;

  /// Listenin altında bırakılacak boşluk: çubuk, arası ve menü.
  static double clearance(BuildContext context) =>
      KkGlass.of(context).fluent ? 24 : height + 24 + _bottom(context);

  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// Ekran okuyucunun söylediği ad (görünen kısa adın uzunu).
  final String? primarySemantics;
  final String? secondarySemantics;

  static double _bottom(BuildContext context) {
    final navigator = Navigator.maybeOf(context);
    final coversNav =
        navigator == null ||
        navigator == Navigator.maybeOf(context, rootNavigator: true);
    return kkIsWide(context) || coversNav
        ? math.max(16, MediaQuery.paddingOf(context).bottom)
        : navClearance(context);
  }

  static Widget _labelled(String text, String? semantics) => semantics == null
      ? Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)
      : Semantics(
          label: semantics,
          excludeSemantics: true,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
        );

  /// Windows'un komut satırındaki düğmeler: ana düğme vurgu renginde, ilk.
  List<Widget> commands(BuildContext context) {
    final secondaryLabel = this.secondaryLabel;
    return [
      FilledButton.icon(
        onPressed: onPrimary,
        icon: const Icon(Icons.content_copy_rounded, size: 16),
        label: _labelled(primaryLabel, primarySemantics),
      ),
      if (secondaryLabel != null)
        OutlinedButton.icon(
          onPressed: onSecondary,
          icon: const Icon(Icons.person_outline_rounded, size: 16),
          label: _labelled(secondaryLabel, secondarySemantics),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    if (glass.fluent) return const SizedBox.shrink();
    final secondaryLabel = this.secondaryLabel;
    Widget labelled(String text, String? semantics) =>
        _labelled(text, semantics);
    // Geçiş dokunuşları almaz: arkasındaki satıra dokunulabilir; yalnızca
    // düğmeler dokunuş alır.
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [glass.ground.withValues(alpha: 0), glass.ground],
                  stops: const [0, 0.45],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 24, 16, _bottom(context)),
          child: Row(
            children: [
              if (secondaryLabel != null) ...[
                Expanded(
                  flex: 2,
                  child: KkPressable(
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(height),
                        backgroundColor: glass.surface2,
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onSurface,
                      ),
                      onPressed: onSecondary,
                      child: labelled(secondaryLabel, secondarySemantics),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 3,
                child: KkPressable(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(height),
                    ),
                    onPressed: onPrimary,
                    child: labelled(primaryLabel, primarySemantics),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
