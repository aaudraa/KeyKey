import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_ambient.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_motion.dart';

/// Ekranların zemini: düz renk; [glow] verilirse tepede yumuşak, sıcak bir
/// ışık (tasarım belgesi, "Tepedeki sıcak ışık"). Süren hareket açıksa
/// ([KkAmbient]) ışık [KkMotion.glowSway]'de bir tur yavaşça yana kayar,
/// hafifçe genişleyip solar (proje sahibi, 2026-12-13); kapalıyken durur ve
/// kare istemez. [scrollOffset] verilirse ışık içerikle birlikte yukarı
/// kayar (YouTube'daki gibi): kaydırınca üstteki sabit şerit zeminle aynı
/// renk olur, en üste dönünce ışık geri gelir. Işık ayrı bir katmanda
/// çizilir; kaydırmak onu yeniden çizdirmez.
///
/// Pil için ışık ekran tazelemesine bağlı değil, [KkMotion.glowFrame]'de
/// bir adım atar (saniyede 20 kare): yumuşak ışık bu hızda kayınca adım
/// görünmez, ama 120 Hz'lik telefonda bile cam yüzeylerin bulanıklığı
/// saniyede yalnızca 20 kez yeniden hesaplanır. Ekran arkada kaldığında
/// (`TickerMode`), uygulama arka plandayken ya da ışık kaydırılıp ekrandan
/// çıktığında adım atılmaz.
class KkBackdrop extends StatefulWidget {
  const new({this.glow, this.scrollOffset, super.key});

  /// Tepedeki ışığın rengi; `null` ise zemin düz.
  final Color? glow;

  /// Ana listenin kaydırma konumu; `null` ise ışık yerinde durur.
  final ValueListenable<double>? scrollOffset;

  @override
  State<KkBackdrop> createState() => _KkBackdropState();
}

class _KkBackdropState extends State<KkBackdrop> {
  /// Salınımın turu, 0..1; ressam bunu dinler.
  final _sway = ValueNotifier<double>(0);

  /// Işığın hareket ettiği toplam süre; durunca bekler, sürünce devam eder.
  final _clock = Stopwatch();
  Timer? _frames;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _syncMotion());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(KkBackdrop old) {
    super.didUpdateWidget(old);
    _syncMotion();
  }

  /// Işık varsa, süren hareket açıksa, ekran öndeyse ve uygulama
  /// görünürse yürür; değilse olduğu yerde durur.
  void _syncMotion() {
    if (!mounted) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final ambient = KkAmbient.of(context);
    final moving =
        ambient &&
        _glow(KkGlass.of(context)) != null &&
        TickerMode.valuesOf(context).enabled &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
    if (!ambient) {
      // Hareket kapalı: ışık durgun hâline döner.
      _clock
        ..stop()
        ..reset();
      _sway.value = 0;
    }
    if (moving && _frames == null) {
      _clock.start();
      _frames = Timer.periodic(KkMotion.glowFrame, (_) => _step());
    } else if (!moving && _frames != null) {
      _clock.stop();
      _frames!.cancel();
      _frames = null;
    }
  }

  void _step() {
    // Işık kaydırılıp ekrandan çıktıysa çizilecek bir şey yok.
    final offset = widget.scrollOffset?.value ?? 0;
    if (offset >= _GlowPainter.height * 1.5) return;
    final period = KkMotion.glowSway.inMicroseconds;
    _sway.value = (_clock.elapsedMicroseconds % period) / period;
  }

  // Windows'ta içerik katmanı düz; tepedeki ışık telefonun dili.
  Color? _glow(KkGlass glass) => glass.fluent ? null : widget.glow;

  @override
  void dispose() {
    _frames?.cancel();
    _lifecycle.dispose();
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    final glow = _glow(glass);
    final ground = glass.fluent ? glass.layer : glass.ground;
    if (glow == null) return ColoredBox(color: ground);
    final light = RepaintBoundary(
      child: CustomPaint(
        painter: _GlowPainter(glow, _sway),
        child: const SizedBox.expand(),
      ),
    );
    final offset = widget.scrollOffset;
    return ColoredBox(
      color: ground,
      child: ClipRect(
        child: offset == null
            ? light
            : ValueListenableBuilder<double>(
                valueListenable: offset,
                // Işık ekrandan çıkınca daha fazla kaydırmak bir şey
                // değiştirmez; yukarı esneme (eksi konum) ışığı indirmez.
                builder: (context, value, child) => Transform.translate(
                  offset: Offset(
                    0,
                    -value.clamp(0, _GlowPainter.height * 1.5).toDouble(),
                  ),
                  child: child,
                ),
                child: light,
              ),
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  new(this.glow, this.sway) : super(repaint: sway);

  final Color glow;

  /// Salınımın turu, 0..1. Sıfırda ışık durgun hâliyle aynıdır.
  final ValueListenable<double> sway;

  /// Işığın merkezinin yüksekliği için ölçü; geniş pencerede de tepede
  /// kalır.
  static const double height = 420;

  /// Merkezin yana kayması (genişliğe oranla) ve dikey salınımı (piksel).
  static const double driftX = 0.14;
  static const double driftY = 18;

  /// Işığın genişleyip daralması ve parlaklığının inip çıkması.
  static const double breathe = 0.07;
  static const double dim = 0.18;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final phase = sway.value * 2 * math.pi;
    // Yana kayış tam tur, dikey ve genişlik iki tur: ışık sekiz çizer gibi
    // dolaşır, aynı yerden geçse de aynı biçimde geçmez.
    final dx = math.sin(phase) * size.width * driftX;
    final dy = math.sin(2 * phase) * driftY;
    final radius = size.width * 0.8 * (1 + breathe * math.sin(2 * phase));
    final strength = 1 - dim * (0.5 - 0.5 * math.cos(phase));
    final core = glow.withValues(alpha: glow.a * strength);
    // Yatayda geniş, dikeyde basık bir elips: daireyi dikeyde ölçekle.
    const squash = 0.55;
    final shader = RadialGradient(
      colors: [
        core,
        core.withValues(alpha: core.a * 0.45),
        core.withValues(alpha: 0),
      ],
      stops: const [0, 0.45, 1],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    canvas
      ..save()
      ..clipRect(rect)
      ..translate(size.width / 2 + dx, height * 0.12 + dy)
      ..scale(1, squash)
      ..drawCircle(Offset.zero, radius, Paint()..shader = shader)
      ..restore();
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.glow != glow || old.sway != sway;
}

/// Ekrandaki ana listenin kaydırma durumu: konum (küçülen başlık için) ve
/// kayıp kaymadığı (zemin kayarken durur). [KkScaffold] kurar.
class KkScrollState extends InheritedWidget {
  const new({
    required this.offset,
    required this.scrolling,
    required super.child,
    super.key,
  });

  final ValueListenable<double> offset;
  final ValueListenable<bool> scrolling;

  static KkScrollState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KkScrollState>();

  @override
  bool updateShouldNotify(KkScrollState old) =>
      old.offset != offset || old.scrolling != scrolling;
}

/// Zeminini kendisi çizen iskelet. Bütün ekranlar bunu kullanır; içindeki
/// `Scaffold` saydamdır. Gövdedeki dikey listenin kaydırmasını
/// [KkScrollState] ile paylaşır.
class KkScaffold extends StatefulWidget {
  const new({
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.extendBody = false,
    this.resizeToAvoidBottomInset,
    this.glow,
    super.key,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final bool extendBody;
  final bool? resizeToAvoidBottomInset;

  /// Tepedeki sıcak ışık; kök ekranlarda `KkGlass.glow`, kayıt
  /// ayrıntısında kaydın rengi. `null` ise zemin düz.
  final Color? glow;

  @override
  State<KkScaffold> createState() => _KkScaffoldState();
}

class _KkScaffoldState extends State<KkScaffold> {
  final _offset = ValueNotifier<double>(0);
  final _scrolling = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _offset.dispose();
    _scrolling.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    // Yalnızca gövdenin kendi dikey listesi; iç içe yatay şeritler sayılmaz.
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    _offset.value = n.metrics.pixels;
    if (n is ScrollStartNotification) {
      _scrolling.value = true;
    } else if (n is ScrollEndNotification) {
      _scrolling.value = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return KkScrollState(
      offset: _offset,
      scrolling: _scrolling,
      child: Stack(
        children: [
          Positioned.fill(
            child: KkBackdrop(glow: widget.glow, scrollOffset: _offset),
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: widget.appBar,
            body: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: widget.body,
            ),
            bottomNavigationBar: widget.bottomNavigationBar,
            extendBody: widget.extendBody,
            resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
          ),
        ],
      ),
    );
  }
}
