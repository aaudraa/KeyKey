import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/ui/kk_motion.dart';

/// Hareketlerin ortak süreleri ve eğrileri ([KkMotion]).
void main() {
  test('süreler belgedeki gibi', () {
    expect(KkMotion.fast, const Duration(milliseconds: 150));
    expect(KkMotion.base, const Duration(milliseconds: 250));
    expect(KkMotion.enter, const Duration(milliseconds: 350));
    expect(KkMotion.panelOpen, const Duration(milliseconds: 400));
    expect(KkMotion.panelClose, const Duration(milliseconds: 200));
    expect(KkMotion.emphasis, const Duration(milliseconds: 450));
    expect(KkMotion.stagger, const Duration(milliseconds: 40));
    expect(KkMotion.staggerMax, 8);
    expect(KkMotion.shake, const Duration(milliseconds: 300));
  });

  test('eğriler belgedeki gibi', () {
    expect(KkMotion.spring, const Cubic(0.2, 1.35, 0.4, 1));
    expect(KkMotion.standard, Curves.easeOutCubic);
    expect(KkMotion.exit, Curves.easeInCubic);
  });

  test('tek hareketler 150-450 ms arasında', () {
    for (final d in [
      KkMotion.fast,
      KkMotion.base,
      KkMotion.enter,
      KkMotion.panelOpen,
      KkMotion.panelClose,
      KkMotion.emphasis,
      KkMotion.shake,
    ]) {
      expect(d.inMilliseconds, inInclusiveRange(150, 450));
    }
  });

  // Animasyonlar kapalıyken süre sıfır: AnimatedSize yerine çocuğun kendisi
  // çizilir; büyüyen çocuk hata vermez, boyut hemen yeni boyuttur (#21).
  testWidgets('KkAnimatedSize süre sıfırken çocuğu doğrudan çiziyor', (
    tester,
  ) async {
    var tall = false;
    late StateSetter update;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return KkAnimatedSize(
                duration: Duration.zero,
                child: SizedBox(width: 10, height: tall ? 100 : 10),
              );
            },
          ),
        ),
      ),
    );
    expect(find.byType(AnimatedSize), findsNothing);
    update(() => tall = true);
    await tester.pump();
    expect(tester.getSize(find.byType(KkAnimatedSize)).height, 100);
  });

  testWidgets('KkAnimatedSize süre varken canlandırıyor', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: KkAnimatedSize(
          duration: KkMotion.base,
          child: SizedBox(width: 10, height: 10),
        ),
      ),
    );
    expect(find.byType(AnimatedSize), findsOneWidget);
  });
}
