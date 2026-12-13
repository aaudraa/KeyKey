import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/features/authenticator/application/otp_clock.dart';

/// [builder]'ı o anki saatle çizer ve [active] iken saniyede dört kez
/// yeniler. Geri sayım ve TOTP kodları bununla güncel kalır.
///
/// Saat bir sonraki çeyrek saniyede uyanan bir `Timer`dır, kare döngüsü
/// değil: `Ticker` her ekran tazelemesinde (60-120 Hz) kare istiyordu ve
/// 2FA ya da Ana sayfa açıkken telefon boşta bile cam bulanıklığıyla
/// birlikte bütün ekranı sürekli yeniden çiziyordu (denetim, 2026-12-13).
/// Ekran arkadayken (`TickerMode`) ve uygulama arka plandayken (`hidden`,
/// `paused`, `detached`) durur; öne dönünce hemen yenilenir. Uygulama
/// görünür ama odaksızken (`inactive`: başka pencereye tıklamak, bölünmüş
/// ekran, bildirim perdesi) çalışmaya devam eder, kod eskimez.
/// [active] `false` ise hiç çalışmaz; HOTP gibi zamana bağlı olmayan
/// kodlar için pil harcanmaz.
class OtpClockBuilder extends ConsumerStatefulWidget {
  const new({required this.active, required this.builder, super.key});

  final bool active;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  ConsumerState<OtpClockBuilder> createState() => _OtpClockBuilderState();
}

class _OtpClockBuilderState extends ConsumerState<OtpClockBuilder> {
  /// Ekranın yenilendiği aralık. Geri sayım halkası bu adımla ilerler.
  static const _refreshStep = 250;

  Timer? _timer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (_) => _sync(fromLifecycle: true),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(OtpClockBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  DateTime _now() => ref.read(otpClockProvider)();

  void _sync({bool fromLifecycle = false}) {
    if (!mounted) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final running =
        widget.active &&
        TickerMode.valuesOf(context).enabled &&
        lifecycle != AppLifecycleState.hidden &&
        lifecycle != AppLifecycleState.paused &&
        lifecycle != AppLifecycleState.detached;
    if (running && _timer == null) {
      // Uygulama öne döndü: kodlar eskimiş olabilir, hemen yeniden çiz.
      // Sekme öne gelince (`didChangeDependencies`) zaten yeniden çizilir.
      if (fromLifecycle) setState(() {});
      _schedule();
    } else if (!running && _timer != null) {
      _timer!.cancel();
      _timer = null;
    }
  }

  /// Bir sonraki çeyrek saniye sınırında uyanır.
  void _schedule() {
    final ms = _now().millisecondsSinceEpoch % _refreshStep;
    _timer = Timer(Duration(milliseconds: _refreshStep - ms), () {
      if (!mounted) return;
      setState(() {});
      _schedule();
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now());
}
