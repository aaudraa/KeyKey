import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_glass.dart';

/// Ekranların zemini: düz renk; [glow] verilirse tepede yumuşak, sıcak bir
/// ışık (tasarım belgesi, "Tepedeki sıcak ışık"). Işık zeminin parçasıdır,
/// içerikle birlikte kaymaz ve hareket etmez; kare istemez.
class KkBackdrop extends StatelessWidget {
  const new({this.glow, super.key});

  /// Tepedeki ışığın rengi; `null` ise zemin düz.
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final glass = KkGlass.of(context);
    // Windows'ta içerik katmanı düz; tepedeki ışık telefonun dili.
    return RepaintBoundary(
      child: CustomPaint(
        painter: glass.fluent
            ? _GlowPainter(glass.layer, null)
            : _GlowPainter(glass.ground, glow),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  new(this.ground, this.glow);

  final Color ground;
  final Color? glow;

  /// Işığın merkezinin yüksekliği için ölçü; geniş pencerede de tepede
  /// kalır.
  static const double height = 420;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = ground);
    final glow = this.glow;
    if (glow == null) return;
    // Yatayda geniş, dikeyde basık bir elips: daireyi dikeyde ölçekle.
    final radius = size.width * 0.8;
    const squash = 0.55;
    final shader = RadialGradient(
      colors: [
        glow,
        glow.withValues(alpha: glow.a * 0.45),
        glow.withValues(alpha: 0),
      ],
      stops: const [0, 0.45, 1],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    canvas
      ..save()
      ..clipRect(rect)
      ..translate(size.width / 2, height * 0.12)
      ..scale(1, squash)
      ..drawCircle(Offset.zero, radius, Paint()..shader = shader)
      ..restore();
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.ground != ground || old.glow != glow;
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
          Positioned.fill(child: KkBackdrop(glow: widget.glow)),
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
