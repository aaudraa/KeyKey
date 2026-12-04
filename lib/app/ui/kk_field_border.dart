import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_metrics.dart';

/// Metin kutusunun yuvarlak çerçevesi. `OutlineInputBorder` gibi çizer, ama
/// etiketi çerçeve çizgisine oturtmaz: etiket kutunun içinde kalır,
/// yazmaya başlayınca yukarı kayar (tasarım belgesi, "Metin kutuları").
class KkFieldBorder extends InputBorder {
  const new({
    super.borderSide = BorderSide.none,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(KkMetrics.fieldRadius),
    ),
  });

  final BorderRadius borderRadius;

  @override
  bool get isOutline => false;

  @override
  KkFieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
  }) => KkFieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  KkFieldBorder scale(double t) => KkFieldBorder(
    borderSide: borderSide.scale(t),
    borderRadius: borderRadius * t,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is KkFieldBorder) {
      return KkFieldBorder(
        borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is KkFieldBorder) {
      return KkFieldBorder(
        borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
        borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
      );
    }
    return super.lerpTo(b, t);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..addRRect(
      borderRadius
          .resolve(textDirection)
          .toRRect(rect)
          .deflate(borderSide.width),
    );

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(borderRadius.resolve(textDirection).toRRect(rect));

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    if (borderSide.style == BorderStyle.none || borderSide.width == 0) return;
    final outer = borderRadius.resolve(textDirection).toRRect(rect);
    canvas.drawRRect(outer.deflate(borderSide.width / 2), borderSide.toPaint());
  }

  @override
  bool operator ==(Object other) =>
      other is KkFieldBorder &&
      other.borderSide == borderSide &&
      other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(borderSide, borderRadius);
}
