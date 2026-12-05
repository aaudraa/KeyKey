import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:keykey/app/ui/keykey_logo.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_motion.dart';
import 'package:keykey/app/ui/kk_shake.dart';

/// Kadranın durumu: bekliyor, açılıyor (parola denetleniyor ya da kabul
/// edildi), reddedildi (yanlış parola).
enum LockDialState { idle, opening, rejected }

/// Kilit ekranının kasa kadranı (tasarım belgesi, "Kilit ekranı"): 72
/// çentikli dış halka, tepesinde sabit işaret, ortada K logolu topuz.
///
/// Halka her karakterde bir çentik ([notchDegrees]) döner. Açılışta hızla
/// bir tur atar ve topuz büyür; reddedilince başa sarar ve sallanır.
/// Animasyonlar kapalıyken hareket anında biter, sallanma olmaz. Süstür:
/// ekran okuyucu görmez.
class LockDial extends StatefulWidget {
  const new({
    required this.turns,
    this.state = LockDialState.idle,
    this.size = defaultSize,
    super.key,
  });

  /// Parola kutusundaki karakter sayısı.
  final int turns;
  final LockDialState state;

  /// Halkanın çapı; topuz bununla orantılıdır (248'de 168).
  final double size;

  static const double defaultSize = 248;
  static const double minSize = 120;

  /// Bir karakterde dönüş: 360 / 72 çentik.
  static const double notchDegrees = 5;
  static const int notches = 72;

  /// Açılışta topuzun son ölçeği.
  static const double openScale = 1.08;

  /// Dönen halka ve topuz (testler için).
  static const Key ringKey = ValueKey('kk-lock-dial-ring');
  static const Key knobKey = ValueKey('kk-lock-dial-knob');

  @override
  State<LockDial> createState() => _LockDialState();
}

class _LockDialState extends State<LockDial> with TickerProviderStateMixin {
  /// Halkanın açısı, derece. Sınırsız: açılışta tam tur eklenir.
  late final AnimationController _ring = AnimationController.unbounded(
    vsync: this,
    value: _target(widget),
  );
  late final AnimationController _knob = AnimationController(
    vsync: this,
    duration: KkMotion.dialSpin,
    value: widget.state == LockDialState.opening ? 1 : 0,
  );
  final _shake = KkShakeController();

  static double _target(LockDial dial) =>
      dial.turns * LockDial.notchDegrees +
      (dial.state == LockDialState.opening ? 360 : 0);

  @override
  void didUpdateWidget(LockDial old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.disableAnimationsOf(context);
    final target = _target(widget);
    final opening = widget.state == LockDialState.opening;
    if (still) {
      _ring.value = target;
      _knob.value = opening ? 1 : 0;
      return;
    }
    if (target != _target(old) || widget.state != old.state) {
      final (duration, curve) = switch (widget.state) {
        LockDialState.opening => (KkMotion.dialSpin, Curves.easeInOutCubic),
        LockDialState.rejected => (KkMotion.dialRewind, Curves.easeOutBack),
        LockDialState.idle => (KkMotion.dialNotch, Curves.easeOutCubic),
      };
      _ring.animateTo(target, duration: duration, curve: curve);
    }
    if (opening && old.state != LockDialState.opening) {
      _knob.forward();
    } else if (!opening && old.state == LockDialState.opening) {
      _knob.reverse();
    }
    if (widget.state == LockDialState.rejected &&
        old.state != LockDialState.rejected) {
      _shake.shake();
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    _knob.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final knob = size * 168 / LockDial.defaultSize;
    final glass = KkGlass.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: KkShake(
        controller: _shake,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _ring,
                builder: (context, child) => Transform.rotate(
                  key: LockDial.ringKey,
                  angle: _ring.value * math.pi / 180,
                  child: child,
                ),
                child: CustomPaint(
                  size: Size.square(size),
                  painter: _RingPainter(
                    fill: glass.fill,
                    edge: glass.hairline,
                    tick: scheme.onSurfaceVariant,
                    longTick: scheme.onSurface,
                  ),
                ),
              ),
              // Tepedeki sabit işaret, mürekkep renginde.
              Positioned(
                top: size * 0.012,
                child: CustomPaint(
                  size: Size(size * 0.05, size * 0.04),
                  painter: _MarkerPainter(scheme.onSurface),
                ),
              ),
              AnimatedBuilder(
                animation: _knob,
                builder: (context, child) => Transform.scale(
                  key: LockDial.knobKey,
                  scale:
                      1 +
                      (LockDial.openScale - 1) *
                          Curves.easeOutBack.transform(_knob.value),
                  child: child,
                ),
                child: LockDialKnob(size: knob),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kadranın ortasındaki topuz: yüzey renginde, hafif kabarık ve gölgeli,
/// kenarında ince tırtıklar; ortada turuncu K logosu, arkasında hafif ışık.
/// Kilit açılınca ana sayfaya geçişte de çizilir.
class LockDialKnob extends StatelessWidget {
  const new({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = Color.alphaBlend(
      Colors.white.withValues(alpha: dark ? 0.06 : 0.7),
      glass.raised,
    );
    final bottom = Color.alphaBlend(
      Colors.black.withValues(alpha: dark ? 0.25 : 0.05),
      glass.raised,
    );
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [top, bottom],
          ),
          boxShadow: [
            BoxShadow(
              color: glass.shadow,
              blurRadius: size * 0.16,
              offset: Offset(0, size * 0.06),
            ),
          ],
        ),
        child: CustomPaint(
          painter: _KnurlPainter(glass.hairline),
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    KeyKeyLogo.color.withValues(alpha: dark ? 0.28 : 0.18),
                    KeyKeyLogo.color.withValues(alpha: 0),
                  ],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.all(size * 0.08),
                child: KeyKeyLogo(size: size * 0.42),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const new({
    required this.fill,
    required this.edge,
    required this.tick,
    required this.longTick,
  });

  final Color fill;
  final Color edge;
  final Color tick;
  final Color longTick;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    canvas
      ..drawCircle(center, radius, Paint()..color = fill)
      ..drawCircle(
        center,
        radius - 0.5,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke,
      );
    final scale = size.width / LockDial.defaultSize;
    final short = Paint()
      ..color = tick.withValues(alpha: 0.4)
      ..strokeWidth = 1.5 * scale
      ..strokeCap = StrokeCap.round;
    final long = Paint()
      ..color = longTick.withValues(alpha: 0.75)
      ..strokeWidth = 2.5 * scale
      ..strokeCap = StrokeCap.round;
    final outer = radius - 10 * scale;
    for (var i = 0; i < LockDial.notches; i++) {
      final major = i % 6 == 0;
      final angle = i * 2 * math.pi / LockDial.notches - math.pi / 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final inner = outer - (major ? 12 : 6) * scale;
      canvas.drawLine(
        center + direction * inner,
        center + direction * outer,
        major ? long : short,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fill != fill ||
      old.edge != edge ||
      old.tick != tick ||
      old.longTick != longTick;
}

class _MarkerPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MarkerPainter old) => old.color != color;
}

class _KnurlPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  static const int _count = 96;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = math.max(1, size.width / 168);
    for (var i = 0; i < _count; i++) {
      final angle = i * 2 * math.pi / _count;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * (radius - size.width * 0.04),
        center + direction * (radius - 1.5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_KnurlPainter old) => old.color != color;
}
