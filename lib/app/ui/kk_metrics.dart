/// Arayüzün ortak ölçüleri (dp ve sp); ekranlar bu değerleri kullanır.
/// Değerler tasarım belgesinin "Yazı" ve "Şekiller ve ölçüler"
/// bölümlerinden. Küçülen görünüştür; dokunma alanı hiçbir yerde
/// [minTouch]'ın altına inmez.
abstract final class KkMetrics {
  /// Kök ekran başlığı ("Kasa", "İyi akşamlar"): 32/40, w700.
  static const double rootTitle = 32;

  /// Kök üst çubuğunun yüksekliği.
  static const double rootBarHeight = 64;

  /// Ayrıntı başlığı (kaydın adı): 28/36.
  static const double detailTitle = 28;

  /// Bölüm başlığı ("Son kullanılanlar"): 20/26.
  static const double sectionTitle = 20;

  /// Alt ekranların üst çubuk başlığı (28-32/700).
  static const double subTitle = 28;

  /// Kayıt satırı: 64; ad 16/w600, alt satır 13.5.
  static const double recordRowHeight = 64;
  static const double cardHeight = recordRowHeight;
  static const double cardTitle = 16;
  static const double cardSubtitle = 13.5;

  /// 2FA satırı.
  static const double otpRowHeight = 72;

  /// Ayar satırı.
  static const double rowHeight = 56;
  static const double rowTitle = 16;
  static const double rowSubtitle = 13;

  /// Form alanının boyu; etiket kutunun içinde durur.
  static const double fieldHeight = 60;

  /// Tanıtım sayfalarındaki çizimin yüksekliği.
  static const double introArtHeight = 240;

  /// Düğme boyları: ekranın altındaki ana eylem, kartın içindeki düğme,
  /// küçük düğme. Düğmeler hap biçimindedir.
  static const double buttonHeight = 56;
  static const double buttonHeightCard = 48;
  static const double buttonHeightSmall = 44;

  /// Köşeler: grup kutusu ve durum kartı, karo, metin kutusu, alt
  /// pencere, + paneli.
  static const double cardRadius = 24;
  static const double tileRadius = 20;
  static const double fieldRadius = 16;
  static const double sheetRadius = 28;
  static const double panelRadius = 36;

  /// Alt menü: hap boyu, yuva, ortadaki "+" dairesi ve alttan boşluk.
  static const double navHeight = 60;
  static const double navSlotWidth = 56;
  static const double navSlotHeight = 48;
  static const double navPlus = 44;
  static const double navBottomGap = 24;

  /// Eski menünün ölçüleri; Görev 5'te menüyle birlikte kalkar.
  static const double navTab = 40;
  static const double addSize = 40;

  /// Kutucuk avatar ve köşesi (44'lükte 14).
  static const double avatar = 44;
  static const double avatarRadius = 14;

  /// Üst çubuktaki daire düğmeler.
  static const double circleButton = 44;

  /// En küçük dokunma alanı.
  static const double minTouch = 48;

  /// En küçük yazı.
  static const double minFont = 11;
}
