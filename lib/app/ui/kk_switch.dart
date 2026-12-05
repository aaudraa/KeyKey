import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';
import 'package:keykey/app/ui/kk_motion.dart';
import 'package:keykey/app/ui/kk_section.dart';

/// Anahtar: 52×32 görünür, 48 boyunda dokunulur. Açıkken iz yazı renginde,
/// topuz zemin renginde; kapalıyken iz ikinci yüzeyde, topuz soluk.
/// Topuz yaylanarak kayar (madde 1.7).
class KkSwitch extends StatelessWidget {
  const new({required this.value, required this.onChanged, super.key});

  /// Testler için izin anahtarı.
  static const trackKey = Key('kk-switch-track');

  static const Size _phoneTrack = Size(52, 32);
  static const double _phoneThumb = 24;

  /// Windows'un ToggleSwitch'i: 40×20, kapalıyken 12'lik koyu düğme boş
  /// izde, açıkken 14'lük beyaz düğme vurgu renginde.
  static const Size _fluentTrack = Size(40, 20);

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final glass = KkGlass.of(context);
    final enabled = onChanged != null;
    final duration = KkMotion.of(context, KkMotion.base);
    final fluent = glass.fluent;
    final track = fluent ? _fluentTrack : _phoneTrack;
    final thumb = fluent ? (value ? 14.0 : 12.0) : _phoneThumb;
    final Color trackColor;
    final Color thumbColor;
    if (fluent) {
      trackColor = value ? glass.brand : Colors.transparent;
      thumbColor = value ? glass.onBrand : scheme.onSurfaceVariant;
    } else {
      trackColor = value ? scheme.onSurface : glass.surface2;
      thumbColor = value ? glass.ground : scheme.onSurfaceVariant;
    }
    return Semantics(
      toggled: value,
      enabled: enabled,
      onTap: enabled ? () => onChanged!(!value) : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: SizedBox(
          width: track.width,
          height: fluent ? 32 : KkMetrics.minTouch,
          child: Center(
            child: Opacity(
              opacity: enabled ? 1 : 0.38,
              child: AnimatedContainer(
                key: trackKey,
                duration: duration,
                curve: Curves.easeOutCubic,
                width: track.width,
                height: track.height,
                padding: EdgeInsets.all(fluent ? 3 : 4),
                decoration: BoxDecoration(
                  color: trackColor,
                  borderRadius: BorderRadius.circular(track.height / 2),
                  border: fluent && !value
                      ? Border.all(color: scheme.onSurfaceVariant)
                      : null,
                ),
                child: AnimatedAlign(
                  duration: duration,
                  curve: KkMotion.spring,
                  alignment: value
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  child: Container(
                    width: thumb,
                    height: thumb,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: thumbColor,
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

/// Anahtarlı ayar satırı (`SwitchListTile`'ın yerine). Satıra dokunmak da
/// değeri çevirir. [info] verilirse anahtarın hemen solunda (i) durur.
class KkSwitchTile extends StatelessWidget {
  const new({
    required this.title,
    required this.value,
    required this.onChanged,
    this.secondary,
    this.subtitle,
    this.infoTitle,
    this.info,
    super.key,
  }) : assert(
         (infoTitle == null) == (info == null),
         'infoTitle ve info birlikte verilir',
       );

  final Widget title;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? secondary;
  final Widget? subtitle;
  final String? infoTitle;
  final String? info;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Semantics(
      toggled: value,
      child: ListTile(
        // Satır düğme bayrağı taşırsa Windows onu düğme sayar ve anahtarın
        // açık/kapalı durumunu Ekran Okuyucusu'na hiç iletmez. Dokunma
        // eylemi düğme bayrağı olmadan da kalır.
        internalAddSemanticForOnTap: false,
        enabled: enabled,
        leading: secondary,
        title: title,
        subtitle: subtitle,
        onTap: enabled ? () => onChanged!(!value) : null,
        contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 4),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (info != null) KkInfoButton(title: infoTitle!, info: info!),
            ExcludeSemantics(
              child: KkSwitch(value: value, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}
