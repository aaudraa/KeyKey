import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';
import 'package:keykey/app/ui/kk_motion.dart';
import 'package:keykey/app/ui/kk_pressable.dart';

/// Menüdeki bir sekme.
class GlassNavItem {
  const new({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Yüzen, tek parça cam hap menü (tasarım belgesi, "Alt menü"): yalnızca
/// simgeler, sıranın ortasında marka renginde "+". Etkin sekmenin arkasında
/// açık renkli bir mercek durur ve sekme değişince yaylanarak kayar. Ad
/// yazılmaz; ipucu ve ekran okuyucu adı söyler.
///
/// Yatayda telefonun alt menüsüdür: `Scaffold(extendBody: true)` ile
/// kullanılır, içerik arkasından kayar; arkasında zeminden saydama giden bir
/// geçiş yazıyı okunur tutar. Dikeyde geniş pencerenin solundaki haptır.
class GlassNavBar extends StatelessWidget {
  const new({
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
    required this.onAdd,
    required this.addLabel,
    this.addOpen = false,
    this.closeLabel,
    this.tabsHidden = false,
    this.axis = Axis.horizontal,
    super.key,
  });

  static const double height = KkMetrics.navHeight;

  /// Ekranın altından boşluk (sistem çubuğu hariç).
  static const double bottomGap = KkMetrics.navBottomGap;

  /// Hapın arkasındaki geçişin boyu.
  static const double fadeHeight = 130;

  /// Testler için hap, "+" ve mercek anahtarları.
  static const pillKey = Key('glass-nav-pill');
  static const addKey = Key('glass-nav-add');
  static const lensKey = Key('glass-nav-lens');

  static const double _inner = (height - KkMetrics.navSlotHeight) / 2;

  /// Hapın ekran kenarına en az uzaklığı.
  static const double _side = 8;

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<GlassNavItem> items;
  final VoidCallback onAdd;
  final String addLabel;

  /// "+" paneli açık: "+" çarpıya döner ve [closeLabel] diye okunur.
  final bool addOpen;
  final String? closeLabel;

  /// "+" paneli açıkken sekmeler ekran okuyucudan gizlenir; odak panelde
  /// kalır.
  final bool tabsHidden;

  /// Yatay: alt menü; dikey: geniş pencerenin sol hapı.
  final Axis axis;

  /// "+" kaçıncı yuvada: sekmelerin ortasında.
  int get _addSlot => items.length ~/ 2;

  int _slotOf(int tab) => tab < _addSlot ? tab : tab + 1;

  /// Ad ve "Sekme 1/4": eski NavigationBar ile aynı okunuş.
  String _semanticLabel(MaterialLocalizations l, int i) =>
      '${items[i].label}\n'
      '${l.tabLabel(tabIndex: i + 1, tabCount: items.length)}';

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    final localizations = MaterialLocalizations.of(context);
    final horizontal = axis == Axis.horizontal;
    final slots = items.length + 1;
    // Dar ekranda yuvalar daralır ama 48 dp'nin altına inmez.
    final extent = horizontal
        ? ((MediaQuery.sizeOf(context).width - _side * 2 - _inner * 2) / slots)
              .clamp(KkMetrics.minTouch, KkMetrics.navSlotWidth)
        : KkMetrics.navSlotWidth;
    const cross = KkMetrics.navSlotHeight;
    final slotSize = horizontal ? Size(extent, cross) : Size(cross, extent);
    final lensAt = _inner + extent * _slotOf(selectedIndex);
    final duration = KkMotion.of(context, KkMotion.base);

    final children =
        <Widget>[
          for (var i = 0; i < items.length; i++)
            ExcludeSemantics(
              excluding: tabsHidden,
              child: _NavTab(
                item: items[i],
                size: slotSize,
                selected: i == selectedIndex,
                semanticLabel: _semanticLabel(localizations, i),
                onTap: () => onSelected(i),
              ),
            ),
        ]..insert(
          _addSlot,
          _AddButton(
            size: slotSize,
            open: addOpen,
            label: addOpen ? closeLabel ?? addLabel : addLabel,
            onTap: onAdd,
          ),
        );

    final mainLength = extent * slots + _inner * 2;
    final pill = GlassSurface(
      key: pillKey,
      blur: true,
      vibrant: true,
      fill: glass.navFill,
      borderRadius: const BorderRadius.all(Radius.circular(height / 2)),
      child: SizedBox(
        width: horizontal ? mainLength : height,
        height: horizontal ? height : mainLength,
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: duration,
              curve: KkMotion.spring,
              left: horizontal ? lensAt : _inner,
              top: horizontal ? _inner : lensAt,
              width: slotSize.width,
              height: slotSize.height,
              child: DecoratedBox(
                key: lensKey,
                decoration: BoxDecoration(
                  color: glass.lens,
                  borderRadius: BorderRadius.circular(cross / 2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(_inner),
              child: Flex(
                direction: axis,
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
            ),
          ],
        ),
      ),
    );

    if (!horizontal) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(start: 16),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: KkRiseIn(child: pill),
        ),
      );
    }

    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // Hapın altından geçen yazı okunur kalsın: zeminden saydama.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: fadeHeight + bottomInset,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    // Üst yarı saydam kalır; geçiş hapın hizasında
                    // koyulaşır, üstündeki satırların yazısı soluklaşmaz.
                    stops: const [0.4, 1],
                    colors: [
                      glass.ground.withValues(alpha: 0),
                      glass.ground.withValues(alpha: 0.85),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              bottom: bottomGap + bottomInset,
              left: _side,
              right: _side,
            ),
            child: KkRiseIn(child: pill),
          ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const new({
    required this.item,
    required this.size,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });

  final GlassNavItem item;
  final Size size;
  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = KkGlass.of(context);
    return Tooltip(
      message: item.label,
      // Ad zaten Semantics'te; ipucu ikinci kez okunmasın.
      excludeFromSemantics: true,
      child: Semantics(
        label: semanticLabel,
        selected: selected,
        button: true,
        onTap: onTap,
        excludeSemantics: true,
        child: KkPressable(
          pressedScale: KkPressable.smallScale,
          child: InkResponse(
            onTap: onTap,
            radius: 26,
            child: SizedBox.fromSize(
              size: size,
              child: Center(
                child: Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 26,
                  color: selected ? theme.colorScheme.onSurface : glass.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const new({
    required this.size,
    required this.open,
    required this.label,
    required this.onTap,
  });

  final Size size;
  final bool open;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        label: label,
        button: true,
        onTap: onTap,
        excludeSemantics: true,
        // Görünen daire 44 dp; dokunma alanı yuvanın tamamı.
        child: KkPressable(
          pressedScale: KkPressable.smallScale,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox.fromSize(
              key: GlassNavBar.addKey,
              size: size,
              child: Center(
                child: SizedBox.square(
                  dimension: KkMetrics.navPlus,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: glass.brand,
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onTap,
                        child: AnimatedRotation(
                          turns: open ? 0.125 : 0,
                          duration: KkMotion.of(context, KkMotion.base),
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            Icons.add_rounded,
                            color: glass.onBrand,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Listelerin sonunda bırakılacak boşluk; son satır menünün altında kalmasın.
const double kNavClearance = GlassNavBar.height + GlassNavBar.bottomGap * 2;

/// Listelerin sonunda bırakılacak bütün boşluk: menü ve altındaki sistem
/// gezinme çubuğu. Android 15+ uygulamayı kenardan kenara çizer; menü
/// çubuğun üstünde durduğu için liste de o kadar yukarıda bitmeli.
///
/// Windows görünümünde alt menü yok; yalnızca 24 piksellik kenar payı.
double navClearance(BuildContext context) => KkGlass.of(context).fluent
    ? 24
    : kNavClearance + MediaQueryData.fromView(View.of(context)).padding.bottom;
