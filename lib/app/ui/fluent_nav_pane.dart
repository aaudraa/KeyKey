import 'package:flutter/material.dart';
import 'package:keykey/app/ui/add_panel.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Windows'un gezinme bölmesi (NavigationView). Tasarım:
/// `resources/docs/windows-gorunumu.md`, "Gezinme bölmesi".
///
/// Üstte ☰ ve **+ Yeni** (menü), sırayla Ana sayfa, Kasa ve 2FA; en altta
/// Kilitle ve Ayarlar. Açıkken [expandedWidth] genişliğinde, simge ve
/// adlarla; kapalıyken [compactWidth], adlar ipucunda.
class FluentNavPane extends StatelessWidget {
  const new({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.expanded,
    required this.onToggle,
    required this.addMenu,
    required this.onAdd,
    required this.onLock,
    this.onMenuChanged,
    this.passwordEnabled = true,
    this.otpEnabled = true,
    this.cameraEnabled = false,
    this.clipboardImageEnabled = false,
    super.key,
  });

  static const double expandedWidth = 260;
  static const double compactWidth = 48;

  /// Bölmenin kendiliğinden açık durduğu en küçük pencere genişliği.
  static const double expandedBreakpoint = 1008;

  /// Ana sayfa, Kasa, 2FA ve Ayarlar; Ayarlar ([settingsIndex]) en altta.
  final List<GlassNavItem> items;
  static const settingsIndex = 3;

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool expanded;
  final VoidCallback onToggle;

  /// **+ Yeni** menüsü; Ctrl+N de bunu açar.
  final MenuController addMenu;
  final ValueChanged<AddChoice> onAdd;
  final VoidCallback onLock;

  /// **+ Yeni** menüsü açıldı (`true`) ya da kapandı.
  final ValueChanged<bool>? onMenuChanged;
  final bool passwordEnabled;
  final bool otpEnabled;
  final bool cameraEnabled;
  final bool clipboardImageEnabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget item(int index) => _PaneItem(
      icon: index == selectedIndex
          ? items[index].selectedIcon
          : items[index].icon,
      label: items[index].label,
      selected: index == selectedIndex,
      expanded: expanded,
      onTap: () => onSelected(index),
    );
    // Tab yukarıdan aşağı: ☰, Yeni, sekmeler, Kilitle, Ayarlar.
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: SizedBox(
        width: expanded ? expandedWidth : compactWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: IconButton(
                  icon: const Icon(Icons.menu_rounded, size: 20),
                  tooltip: l10n.navPaneToggle,
                  onPressed: onToggle,
                ),
              ),
            ),
            const SizedBox(height: 4),
            _NewButton(
              expanded: expanded,
              controller: addMenu,
              entries: _menu(l10n),
              onMenuChanged: onMenuChanged,
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < settingsIndex; i++) item(i),
            const Spacer(),
            _PaneItem(
              icon: Icons.lock_outline_rounded,
              label: l10n.navLock,
              selected: false,
              expanded: expanded,
              onTap: onLock,
            ),
            item(settingsIndex),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  List<Widget> _menu(AppLocalizations l10n) {
    Widget entry(
      IconData icon,
      String label,
      AddChoice choice, {
      bool enabled = true,
    }) => MenuItemButton(
      leadingIcon: Icon(icon, size: 18),
      onPressed: enabled ? () => onAdd(choice) : null,
      child: Text(label),
    );
    return [
      entry(
        Icons.key_rounded,
        l10n.addPassword,
        AddChoice.password,
        enabled: passwordEnabled,
      ),
      SubmenuButton(
        leadingIcon: const Icon(Icons.shield_outlined, size: 18),
        menuChildren: otpEnabled
            ? [
                if (cameraEnabled)
                  entry(
                    Icons.qr_code_scanner_rounded,
                    l10n.otpAddScan,
                    AddChoice.otpScan,
                  ),
                entry(
                  Icons.image_outlined,
                  l10n.otpAddImage,
                  AddChoice.otpImage,
                ),
                if (clipboardImageEnabled)
                  MenuItemButton(
                    leadingIcon: const Icon(
                      Icons.content_paste_rounded,
                      size: 18,
                    ),
                    onPressed: () => onAdd(AddChoice.otpClipboard),
                    // Win+Shift+S ipucu menüde de görünür; yoksa pano
                    // yolunu bilen olmaz.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(l10n.otpPasteQrImage),
                            const SizedBox(height: 2),
                            Builder(
                              builder: (context) => Text(
                                l10n.otpPasteQrHint,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                entry(
                  Icons.keyboard_outlined,
                  l10n.otpAddManual,
                  AddChoice.otpManual,
                ),
                entry(
                  Icons.download_rounded,
                  l10n.otpAddImport,
                  AddChoice.otpImport,
                ),
              ]
            : const [],
        child: Text(l10n.addOtp),
      ),
      entry(
        Icons.credit_card_rounded,
        l10n.addCard,
        AddChoice.card,
        enabled: passwordEnabled,
      ),
      entry(
        Icons.sticky_note_2_outlined,
        l10n.addNote,
        AddChoice.note,
        enabled: passwordEnabled,
      ),
      const Divider(height: 9),
      entry(Icons.auto_awesome_rounded, l10n.addGenerator, AddChoice.generator),
    ];
  }
}

/// **+ Yeni**: Windows'un vurgu düğmesi; menüyü açıp kapatır.
class _NewButton extends StatelessWidget {
  const new({
    required this.expanded,
    required this.controller,
    required this.entries,
    this.onMenuChanged,
  });

  final bool expanded;
  final MenuController controller;
  final List<Widget> entries;
  final ValueChanged<bool>? onMenuChanged;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).navNew;
    return MenuAnchor(
      controller: controller,
      menuChildren: entries,
      alignmentOffset: const Offset(0, 4),
      onOpen: () => onMenuChanged?.call(true),
      onClose: () => onMenuChanged?.call(false),
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: expanded
              ? FilledButton.icon(
                  key: GlassNavBar.addKey,
                  onPressed: toggle,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(label),
                  style: FilledButton.styleFrom(
                    alignment: AlignmentDirectional.centerStart,
                  ),
                )
              : IconButton.filled(
                  key: GlassNavBar.addKey,
                  onPressed: toggle,
                  tooltip: label,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  style: IconButton.styleFrom(
                    backgroundColor: KkGlass.of(context).brand,
                    foregroundColor: KkGlass.of(context).onBrand,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(4)),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

/// Bölmenin bir satırı: hafif dolgu ve seçiliyse solda vurgu çizgisi.
class _PaneItem extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    const radius = BorderRadius.all(Radius.circular(4));
    final row = SizedBox(
      height: 36,
      child: Row(
        children: [
          // Seçili satırın vurgu çizgisi.
          Container(
            width: 3,
            height: 16,
            decoration: BoxDecoration(
              color: selected ? glass.brand : Colors.transparent,
              borderRadius: const BorderRadius.all(Radius.circular(2)),
            ),
          ),
          const SizedBox(width: 9),
          Icon(icon, size: 20, color: ink),
          if (expanded) ...[
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: ink,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    final tile = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          selected: selected,
          label: expanded ? null : label,
          child: Material(
            color: selected ? ink.withValues(alpha: 0.06) : Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              hoverColor: ink.withValues(alpha: 0.04),
              highlightColor: ink.withValues(alpha: 0.03),
              splashFactory: NoSplash.splashFactory,
              child: row,
            ),
          ),
        ),
      ),
    );
    return expanded ? tile : Tooltip(message: label, child: tile);
  }
}
