import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_entrance.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';
import 'package:keykey/app/ui/kk_motion.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// "+" kutusunda seçilebilecek ekleme yolları.
enum AddChoice {
  password,
  card,
  note,
  otpScan,
  otpImage,
  otpClipboard,
  otpManual,
  otpImport,

  /// Parola üretici, tek başına (kayıt açmadan).
  generator,
}

/// Menüdeki "+" ile açılan kutu (tasarım belgesi, "+ paneli"): arkada
/// kararan ve bulanan ekran, alttan kenarlara 8 içeride açılan ve menüyü
/// örten cam pencere. 2×2 kutuda Parola, 2FA kodu, Kart ve Not; altta
/// "Güçlü parola üret". "2FA kodu" aynı pencerede ikinci sayfaya geçer.
class AddPanel extends StatefulWidget {
  const new({
    required this.passwordEnabled,
    required this.otpEnabled,
    required this.onChosen,
    required this.onDismiss,
    this.animation = kAlwaysCompleteAnimation,
    this.cameraEnabled = true,
    this.clipboardImageEnabled = false,
    super.key,
  });

  /// Seçeneklerin durduğu cam kutu.
  static const boxKey = Key('add-panel-box');

  /// İlk sayfadaki büyük kutular (testler için).
  static Key tileKey(AddChoice choice) => ValueKey('add-panel-${choice.name}');

  /// Pencerenin kenarlardan boşluğu ve köşesi.
  static const double inset = 8;
  static const double radius = 36;

  /// Geniş penceredeki en büyük genişlik.
  static const double maxWidth = 520;

  /// Kayıtlar yüklenmeden "Parola" etkisizdir.
  final bool passwordEnabled;

  /// Hesaplar yüklenmeden "2FA kodu" etkisizdir.
  final bool otpEnabled;
  final ValueChanged<AddChoice> onChosen;
  final VoidCallback onDismiss;

  /// Açılış (0 → 1) ve kapanış (1 → 0) ilerlemesi.
  final Animation<double> animation;

  /// Kameradan QR okuma var mı; yoksa "QR kodu tara" gösterilmez.
  final bool cameraEnabled;

  /// Panodaki görselden QR okuma var mı (Windows).
  final bool clipboardImageEnabled;

  @override
  State<AddPanel> createState() => _AddPanelState();
}

class _AddPanelState extends State<AddPanel> {
  bool _otpPage = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final glass = KkGlass.of(context);
    final theme = Theme.of(context);
    final animation = widget.animation;
    // Pencere menünün üstüne açılır; altta yalnızca sistem çubuğu kadar
    // boşluk kalır.
    final bottom =
        MediaQueryData.fromView(View.of(context)).padding.bottom +
        AddPanel.inset;
    // Geniş pencerede en çok [maxWidth] genişliğinde, ortada.
    final width = MediaQuery.sizeOf(context).width;
    final side = max(AddPanel.inset, (width - AddPanel.maxWidth) / 2);
    final spring = CurvedAnimation(
      parent: animation,
      curve: KkMotion.spring,
      reverseCurve: Curves.easeInCubic,
    );

    final Widget page;
    if (_otpPage) {
      final rows = [
        if (widget.cameraEnabled)
          _PanelRow(
            icon: Icons.qr_code_scanner_rounded,
            title: l10n.otpAddScan,
            onTap: () => widget.onChosen(AddChoice.otpScan),
          ),
        _PanelRow(
          icon: Icons.image_outlined,
          title: l10n.otpAddImage,
          onTap: () => widget.onChosen(AddChoice.otpImage),
        ),
        if (widget.clipboardImageEnabled)
          _PanelRow(
            icon: Icons.content_paste_rounded,
            title: l10n.otpPasteQrImage,
            hint: l10n.otpPasteQrHint,
            onTap: () => widget.onChosen(AddChoice.otpClipboard),
          ),
        _PanelRow(
          icon: Icons.keyboard_outlined,
          title: l10n.otpAddManual,
          onTap: () => widget.onChosen(AddChoice.otpManual),
        ),
        _PanelRow(
          icon: Icons.download_rounded,
          title: l10n.otpAddImport,
          onTap: () => widget.onChosen(AddChoice.otpImport),
        ),
      ];
      page = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++)
            KkEntrance(index: i, child: rows[i]),
        ],
      );
    } else {
      final records = widget.passwordEnabled;
      Widget tile(
        int index,
        AddChoice choice,
        KkItemColor color,
        IconData icon,
        String title,
        String hint, {
        required bool enabled,
        VoidCallback? onTap,
      }) => Expanded(
        child: KkEntrance(
          index: index,
          child: _PanelTile(
            key: AddPanel.tileKey(choice),
            color: color,
            icon: icon,
            title: title,
            hint: hint,
            onTap: enabled ? onTap ?? () => widget.onChosen(choice) : null,
          ),
        ),
      );
      page = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Aynı satırdaki kutular eşit boyda; uzun açıklama ikisini birden
            // uzatır.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tile(
                    0,
                    AddChoice.password,
                    KkItemColor.blue,
                    Icons.key_rounded,
                    l10n.addPassword,
                    l10n.addPasswordHint,
                    enabled: records,
                  ),
                  const SizedBox(width: 10),
                  tile(
                    1,
                    AddChoice.otpManual,
                    KkItemColor.peach,
                    Icons.shield_outlined,
                    l10n.addOtp,
                    l10n.addOtpHint,
                    enabled: widget.otpEnabled,
                    onTap: () => setState(() => _otpPage = true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Aynı satırdaki kutular eşit boyda; uzun açıklama ikisini birden
            // uzatır.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tile(
                    2,
                    AddChoice.card,
                    KkItemColor.green,
                    Icons.credit_card_rounded,
                    l10n.addCard,
                    l10n.addCardHint,
                    enabled: records,
                  ),
                  const SizedBox(width: 10),
                  tile(
                    3,
                    AddChoice.note,
                    KkItemColor.purple,
                    Icons.sticky_note_2_outlined,
                    l10n.addNote,
                    l10n.addNoteHint,
                    enabled: records,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            KkEntrance(
              index: 4,
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: glass.surface2,
                  foregroundColor: theme.colorScheme.onSurface,
                  iconColor: theme.colorScheme.onSurface,
                ),
                onPressed: () => widget.onChosen(AddChoice.generator),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text(l10n.addGenerator),
              ),
            ),
          ],
        ),
      );
    }

    final header = Padding(
      padding: EdgeInsetsDirectional.only(
        start: _otpPage ? 4 : 20,
        end: 8,
        bottom: 8,
      ),
      child: Row(
        children: [
          if (_otpPage)
            IconButton(
              tooltip: l10n.addBack,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => setState(() => _otpPage = false),
            ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                _otpPage ? l10n.addOtp : l10n.addTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.addClose,
            icon: const Icon(Icons.close_rounded),
            onPressed: widget.onDismiss,
          ),
        ],
      ),
    );

    // Tutamak: alt pencere olduğunu söyler.
    final handle = Center(
      child: Container(
        margin: const EdgeInsets.only(top: 10, bottom: 6),
        width: 36,
        height: 5,
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );

    final box = GlassSurface(
      key: AddPanel.boxKey,
      blur: true,
      strong: true,
      borderRadius: const BorderRadius.all(Radius.circular(AddPanel.radius)),
      child: Material(
        type: MaterialType.transparency,
        child: KkAnimatedSize(
          duration: KkMotion.of(context, KkMotion.base),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: AnimatedSwitcher(
            duration: KkMotion.of(context, KkMotion.base),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0.08, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KkEntranceScope(
              key: ValueKey(_otpPage),
              // Yatay ekranda ya da büyük yazıda kutu sığmazsa kayar.
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [handle, header, page],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onDismiss,
              child: FadeTransition(
                opacity: animation,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: ColoredBox(color: glass.scrim),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: side,
          right: side,
          bottom: bottom,
          // Yalnız alttan konumlanan kutunun yüksekliği sınırsızdır; ekranın
          // üstünden taşmasın.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: max(
                0,
                MediaQuery.sizeOf(context).height -
                    bottom -
                    MediaQuery.paddingOf(context).top -
                    8,
              ),
            ),
            child: FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                // "+"dan büyüyerek, yay eğrisiyle.
                scale: Tween<double>(begin: 0.6, end: 1).animate(spring),
                alignment: Alignment.bottomCenter,
                child: Semantics(
                  scopesRoute: true,
                  namesRoute: true,
                  explicitChildNodes: true,
                  label: l10n.addTitle,
                  child: box,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// İlk sayfadaki büyük kutu: renkli dairede simge, ad (16/700) ve kısa
/// açıklama (13, soluk). Yüksekliği 116, köşesi 24.
class _PanelTile extends StatelessWidget {
  const new({
    required this.color,
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
    super.key,
  });

  final KkItemColor color;
  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = KkGlass.of(context);
    final tone = itemToneOf(color, theme.brightness);
    const radius = BorderRadius.all(Radius.circular(24));
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Material(
        color: glass.surface2,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 116),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: tone.bg,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(
                        dimension: 40,
                        child: Icon(icon, size: 22, color: tone.fg),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 13,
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

class _PanelRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.onTap,
    this.hint,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                KkIconBox(icon: icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: KkMetrics.cardTitle,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (hint != null)
                        Text(
                          hint!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: KkMetrics.cardSubtitle,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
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
