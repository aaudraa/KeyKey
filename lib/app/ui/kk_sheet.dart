import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';
import 'package:keykey/app/ui/kk_motion.dart';

/// Pencerenin üst köşeleri.
const _sheetRadius = BorderRadius.vertical(
  top: Radius.circular(KkMetrics.sheetRadius),
);

/// Alttan açılan dolu pencere (cam yalnızca alt menüde). Yaylanarak
/// açılır, aşağı çekince parmağı izler. [expandable] ise kullanıcı
/// yukarı çekerek büyütebilir (uzun listeler ve arama için).
Future<T?> showKkSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool expandable = false,
}) {
  // Windows görünümünde alttan açılan pencere yerine ortada iletişim kutusu
  // (resources/docs/windows-gorunumu.md).
  if (KkGlass.of(context).fluent) {
    return showDialog<T>(
      context: context,
      barrierColor: KkGlass.of(context).scrim,
      builder: (context) {
        final height = MediaQuery.sizeOf(context).height;
        return Dialog(
          insetPadding: const EdgeInsets.all(24),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: height * (expandable ? 0.85 : 0.9),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                top: 16,
                bottom: 8 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: expandable
                  ? builder(context)
                  : SingleChildScrollView(child: builder(context)),
            ),
          ),
        );
      },
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    // Sekmenin kendi navigatöründe açılırsa yüzen menünün altında kalır.
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    barrierColor: KkGlass.of(context).scrim,
    sheetAnimationStyle: AnimationStyle(
      duration: KkMotion.of(context, KkMotion.panelOpen),
      reverseDuration: KkMotion.of(context, KkMotion.panelClose),
      curve: KkMotion.spring,
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (context) {
      if (!expandable) {
        return _SheetFrame(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(child: builder(context)),
          ),
        );
      }
      return DraggableScrollableSheet(
        expand: false,
        minChildSize: 0.3,
        maxChildSize: 0.95,
        builder: (context, controller) => _SheetFrame(
          child: PrimaryScrollController(
            controller: controller,
            child: builder(context),
          ),
        ),
      );
    },
  );
}

/// Pencerenin gövdesi ve tutamağı. Gövde, yay açılışında pencere yerini
/// biraz aşınca altta boşluk görünmesin diye ekranın altına doğru uzar.
class _SheetFrame extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: -80,
          child: GlassSurface(
            fill: glass.raised,
            borderRadius: _sheetRadius,
            child: const SizedBox.expand(),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 14),
              child: ExcludeSemantics(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: glass.accent.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            Flexible(child: child),
          ],
        ),
      ],
    );
  }
}

/// Alt penceredeki düzen: başlık, içerik ve en altta düğmeler. Eski
/// `AlertDialog` düzeninin karşılığı.
class KkSheetContent extends StatelessWidget {
  const new({
    required this.title,
    required this.actions,
    this.child,
    super.key,
  });

  final String title;
  final Widget? child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (child != null) ...[const SizedBox(height: 12), child!],
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: actions,
          ),
        ],
      ),
    );
  }
}

/// Onay penceresi; ortada açılan kutunun yerine alttan açılır. Onaylanırsa
/// `true`, vazgeçilir ya da kapatılırsa `false`.
Future<bool> showKkConfirm(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required String cancelLabel,
  String? message,
  bool destructive = false,
}) async {
  final result = await showKkSheet<bool>(
    context,
    builder: (context) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 12),
              Text(message, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 24),
            FilledButton(
              style: destructive ? kkDangerButtonStyle(scheme) : null,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(cancelLabel),
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}

/// Geri alınamayan ya da tehlikeli işin düğmesi: temadaki turuncu yerine
/// düz hata rengi.
ButtonStyle kkDangerButtonStyle(ColorScheme scheme) => ButtonStyle(
  foregroundColor: WidgetStatePropertyAll(scheme.onError),
  iconColor: WidgetStatePropertyAll(scheme.onError),
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.disabled)
        ? scheme.error.withValues(alpha: 0.38)
        : scheme.error,
  ),
);

/// Ekranın ana düğmesi olmayan dolu düğme (ör. ayarlardaki "Yedekle"):
/// turuncu yerine yazı renginde dolgu. Turuncu ekranda en çok bir yerde.
ButtonStyle kkNeutralButtonStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return ButtonStyle(
    foregroundColor: WidgetStatePropertyAll(scheme.onPrimary),
    iconColor: WidgetStatePropertyAll(scheme.onPrimary),
    overlayColor: WidgetStatePropertyAll(
      scheme.onPrimary.withValues(alpha: 0.10),
    ),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? scheme.onSurface.withValues(alpha: 0.12)
          : scheme.onSurface,
    ),
  );
}
