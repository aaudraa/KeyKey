import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_motion.dart';

/// Kilit açılışı: kasa altta hazır çizilir ve dokunulabilir; üstünde kilit
/// ekranının kadran topuzu ([child]) [KkMotion.emphasis] boyunca büyüyerek
/// solar, sonra katman ağaçtan kalkar (tasarım belgesi, "Kilit ekranı").
/// Kartlar kendi giriş hareketleriyle alttan yükselir. Animasyonlar
/// kapalıyken hiç çizilmez.
class KkUnlockReveal extends StatefulWidget {
  const new({required this.child, this.contentKey, super.key});

  /// Büyüyen katman: kilit ekranındaki topuz.
  final Widget child;

  /// Katmanın anahtarı (testler için).
  final Key? contentKey;

  /// Topuzun son ölçeği.
  static const double endScale = 1.8;

  @override
  State<KkUnlockReveal> createState() => _KkUnlockRevealState();
}

class _KkUnlockRevealState extends State<KkUnlockReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion =
      AnimationController(vsync: this, duration: KkMotion.emphasis)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) setState(() {});
        });
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 1;
    } else {
      _motion.forward();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_motion.isCompleted) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          key: widget.contentKey,
          animation: _motion,
          builder: (context, child) {
            final t = KkMotion.standard.transform(_motion.value);
            return Opacity(
              opacity: 1 - t,
              child: Transform.scale(
                scale: 1 + (KkUnlockReveal.endScale - 1) * t,
                child: child,
              ),
            );
          },
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}
