import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hareketlerin ortak süreleri ve eğrileri. Ekranlar
/// süre ya da eğri yazmaz; bir tarama testi bunu denetler.
abstract final class KkMotion {
  /// Basma, simge değişimi.
  static const fast = Duration(milliseconds: 150);

  /// Solma, kayma, anahtar.
  static const base = Duration(milliseconds: 250);

  /// Öğe girişi, ekran geçişi.
  static const enter = Duration(milliseconds: 350);

  /// Kutu ve pencerelerin açılışı ve kapanışı.
  static const panelOpen = Duration(milliseconds: 400);
  static const panelClose = Duration(milliseconds: 200);

  /// Kilit açılışı, kaydetme onayı.
  static const emphasis = Duration(milliseconds: 450);

  /// Sıradaki öğeler arası gecikme; gecikme [staggerMax]. öğede durur.
  static const stagger = Duration(milliseconds: 40);
  static const staggerMax = 8;

  /// Kopyala simgesinin onay işareti olarak kaldığı süre.
  static const copyHold = Duration(seconds: 1);

  /// Son kaydedilen kartın parlamak için beklediği en uzun süre; kart bu
  /// sürede ekrana gelmezse parlamaz.
  static const savedFlashWindow = Duration(seconds: 3);

  /// Hatada kutunun titremesi (üç salınım).
  static const shake = Duration(milliseconds: 300);

  /// Parola göster/gizle: karakter başına adım, toplamda en çok
  /// [secretMax] (madde 3.1).
  static const secretPerChar = Duration(milliseconds: 12);
  static const secretMax = Duration(milliseconds: 300);

  /// Üretilen parolanın süs karakterlerle karışma süresi (madde 3.2).
  static const scramble = Duration(milliseconds: 250);

  /// 2FA kodunda değişen rakamlar arası gecikme (madde 3.4).
  static const rollStagger = Duration(milliseconds: 20);

  /// Süren hareketler: kilit ekranında lekelerin ve logonun döngüsü,
  /// diğer ekranlarda daha sakin kayan zemin.
  static const drift = Duration(seconds: 24);
  static const calmDrift = Duration(seconds: 36);

  /// Tepedeki ışığın bir salınımı: yana kayıp geri gelir, hafifçe solup
  /// parlar. Gözü yormayacak kadar yavaş, fark edilecek kadar hızlı.
  static const glowSway = Duration(seconds: 14);

  /// Işığın bir adımı: saniyede 20 kare, pil ve cam bulanıklığı için.
  static const glowFrame = Duration(milliseconds: 50);

  /// Kilit ekranında parmak izi simgesinin bir nefesi (madde 4.2).
  static const breath = Duration(milliseconds: 2400);

  /// Kasa kadranı: bir çentiklik dönüş, açılıştaki hızlı tur, yanlış
  /// parolada başa sarma.
  static const dialNotch = Duration(milliseconds: 180);
  static const dialSpin = Duration(milliseconds: 700);
  static const dialRewind = Duration(milliseconds: 420);

  /// Tanıtım sayfasındaki çizimin giriş hareketi.
  static const introEnter = Duration(milliseconds: 1600);

  /// Tanıtımın menü sayfasında bir simgenin vurgulu kaldığı süre.
  static const introTourStep = Duration(milliseconds: 900);

  /// Üstten inen bildirimin ekranda kaldığı süre; düğmeli bildirimde daha
  /// uzun, çünkü üstteki düğmeye ulaşmak zaman alıyor.
  static const snack = Duration(seconds: 4);
  static const snackWithAction = Duration(seconds: 6);

  /// Hafifçe hedefi geçip yerine oturan yay eğrisi.
  static const Curve spring = Cubic(0.2, 1.35, 0.4, 1);

  /// Kayma ve solma.
  static const Curve standard = Curves.easeOutCubic;

  /// Çıkışlar.
  static const Curve exit = Curves.easeInCubic;

  /// Telefonda "animasyonları kaldır" açıksa sıfır, değilse [duration].
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Sürekli hareketleri (kilit ekranındaki kayan lekeler, süzülen simge)
/// açar. Testler kare beklemeden bitsin diye `false` verir.
final ambientMotionProvider = Provider<bool>((_) => true);

/// Boyut değişimini canlandıran [AnimatedSize]; süre sıfırsa (animasyonlar
/// kapalı) çocuğu olduğu gibi çizer. Sıfır süreli `AnimatedSize`, çocuğu
/// büyüyünce kendi yerleşimi sırasında kendini yeniden kirletir ve
/// Flutter'ın çerçeve doğrulaması düşer (#21).
class KkAnimatedSize extends StatelessWidget {
  const new({
    required this.duration,
    required this.child,
    this.curve = Curves.linear,
    this.alignment = Alignment.center,
    super.key,
  });

  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => duration == Duration.zero
      ? child
      : AnimatedSize(
          duration: duration,
          curve: curve,
          alignment: alignment,
          child: child,
        );
}
