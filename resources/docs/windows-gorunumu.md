# Windows görünümü

**Durum:** 1.16.0 ile. Proje sahibinin isteği (2026-12-04): "Bilgisayar sürümü hiç bir Windows programı gibi hissettirmiyor; emülatörde Android uygulaması kullanıyormuşum gibi, ağırlığı yok. Windows programı gibi tasarlayıp uygular mısın?" Proje sahibi o gece uyuyordu ve kararları bana bıraktı; buradaki her seçim benim kararım.

## Neden

Faz 4'ün yeni tasarımı telefon için çizildi: 56 piksellik hap düğmeler, 24 piksellik yuvarlak kartlar, iri başlıklar, yalnızca simgeli gezinme. Windows'ta aynı ölçüler büyük bir ekrana gerilince sonuç "büyütülmüş telefon" oluyor. Windows programları başka bir dil konuşur (Fluent, WinUI 3): solda adlı gezinme bölmesi, sıkı ölçüler (32 piksellik denetimler), küçük köşeler (4 ve 8), ince çizgili katmanlar, üstte komut çubukları, sağ tık menüleri, sistem yazı tipi.

## Hedefler

- KeyKey Windows'ta Ayarlar ya da Microsoft Store gibi bir WinUI 3 uygulaması gibi görünsün ve davransın.
- Android hiç değişmez (karşı hedef).
- Bütün özellikler aynı yerde kalır; yalnızca görünüm ve yerleşim Windows'a uyar.

## Hedef olmayanlar

- `fluent_ui` gibi ayrı bir arayüz kütüphanesi. Her ekranı ikinci kez yazdırırdı; bağımlılık listesi büyürdü. Material bileşenleri Fluent ölçü ve renkleriyle giydirilir.
- Gerçek Mica (pencerenin arkasındaki masaüstü renginin süzülmesi). Flutter penceresinin saydam olmasını ister; Windows 10'da yok ve kırılgan. Mica'nın düz rengi kullanılır, başlık çubuğu aynı renge boyanır.
- Pencere çerçevesini kendimiz çizmek (özel başlık çubuğu). Windows'un kendi başlık çubuğu ve düğmeleri kalır; rengi uygulamayla aynı olur.

## Tasarım

### Renk ve yazı

- **Yazı tipi:** Windows 11'in Segoe UI Variable'ı (yoksa Segoe UI). Gövde 14, ikincil 12, alt başlık 20 yarı kalın, sayfa başlığı 28 yarı kalın (Fluent'in tip ölçeği).
- **Katmanlar:** pencere zemini Mica'nın düz rengi (açık `#F3F3F3`, koyu `#202020`); içerik katmanı bir ton açık (açık `#F9F9F9`, koyu `#272727`), sol üst köşesi 8 piksel yuvarlak ve ince çizgili; kartlar beyaz (koyu `#2B2B2B`) ve 1 piksel çizgili.
- **Vurgu:** KeyKey turuncusu. Açık temada beyaz yazının 4.5:1 tuttuğu koyu turuncu (`#C2470C`), koyuda açık turuncu (`#FF8A4C`) üstünde koyu yazı. Ana düğme, seçili gezinme çizgisi ve odak çizgisi vurgu renginde. (Telefonda ana düğme mürekkep rengi; Windows'ta vurgu rengi, çünkü Windows'un ana düğmesi böyle.)
- **Denetimler:** düğmeler 32 piksel, köşe 4; metin kutuları 32 piksel, köşe 4, 1 piksel çizgi, odakta 2 piksellik vurgu renkli çerçeve. (WinUI'de odakta yalnızca alt çizgi kalınlaşır; Material'in kutusunda bu, kutunun alt kenarı kaybolmuş gibi görünüyordu. Bütün çerçeve daha okunur.)

### Pencere

- **Başlık çubuğu** zeminle aynı renge boyanır (Windows 11, `DWMWA_CAPTION_COLOR`), yazısı temaya göre; koyu temada koyu çerçeve. Tema değişince renk de değişir. Windows 10'da sistem çubuğu kalır.

### Gezinme bölmesi

Alttaki hap menü ve dar ray yerine Windows'un gezinme bölmesi (NavigationView):

- **Geniş pencerede** (1008 piksel ve üstü) 260 piksel, simge ve adlarla; daha darda 48 piksel, yalnızca simgeler (adlar ipucunda). En üstteki düğme (☰) bölmeyi açıp kapatır.
- Üstte **+ Yeni** vurgu düğmesi: Parola, 2FA kodu (alt menü: görsel, pano, elle, içe aktar), Kart, Not ve Güçlü parola üret bir menüde açılır (telefondaki + paneli yerine). Pano satırının altında Win+Shift+S ipucu durur. Ctrl+N menüyü açar, Esc kapatır.
- Sırayla **Ana sayfa**, **Kasa**, **2FA**; en altta **Kilitle** ve **Ayarlar** (Windows uygulamalarında ayarlar altta durur).
- Seçili satırda hafif dolgu ve solda 3×16 piksellik vurgu çizgisi; fareyle üstüne gelince dolgu.
- Dar pencerede de (840'ın altı) bölme kalır, 48 piksel; telefondaki alt menü Windows'ta hiç görünmez. Liste ile ayrıntı 840'ın altında yine üst üste.
- Bölmenin satırları 36 piksel (WinUI'nin ölçüsü). Fareyle kullanılan bir pencerede telefondaki 48 piksel kuralı yerine WCAG 2.5.8'in 24 pikseli denetlenir.
- İçerik katmanı bölmenin sağında, sol üst köşesi 8 piksel yuvarlak, sol ve üst kenarında ince çizgi.

### Sayfalar

- Sayfa başlığı 28 yarı kalın, başlık satırının sağında komut düğmeleri.
- **Kayıt ayrıntısı** (Kasa'nın sağ bölmesi): üstte avatar, ad ve alan adı; altında komut satırı: **Parolayı kopyala** (vurgu), **Kullanıcı adı** (kopyalar), sonra yalnızca simgeli 32 × 32 **Düzenle**, **Favori**, **Siteyi aç** (adları ipucunda; WinUI'nin sıkı komut düğmeleri gibi). Klasöre taşı ve Çöp kutusu sağ üstteki ⋯ menüsünde kalır. Telefondaki iri yuvarlak düğmeler ve alttaki eylem çubuğu Windows'ta yok. Bölme darsa satır alta kayar. Kart ve not ayrıntısı da aynı.
- **Listeler:** satırlar 48 piksel, baştaki görsel 32, başlık 14, alt satır 12. Parola satırına sağ tıklayınca menü: Kullanıcı adını kopyala, Parolayı kopyala, Düzenle, Favorilere ekle/çıkar, Çöp kutusuna taşı (Geri al bildirimiyle). Toplu seçimde sağ tık menüsü yok.
- **Kartlar ve gruplar:** köşe 8, 1 piksel çizgi, gölge yok (WinUI'nin katmanları gölgesiz).
- **Üst çubuk düğmeleri** (geri, ⋯, kilit): telefondaki 52'lik daireler yerine 32 piksellik, köşesi 4, dolgusuz düğmeler; fareyle üstüne gelince hafif dolgu.
- **Anahtar** (ToggleSwitch): 40 × 20; kapalıyken boş iz, ince çizgi ve 12'lik koyu düğme; açıkken vurgu renginde iz ve beyaz düğme.
- **Formlar:** alanların çevresinde telefondaki cam kart yok; çerçeveyi metin kutusu çizer (köşe 4, ince çizgi, etiket kutunun içinde).
- **Alt pencereler** (parola üretici, seçimler, ayrıntılar): telefonda alttan açılır; Windows'ta ortada, en fazla 560 piksel genişliğinde bir iletişim kutusu.
- **Denetimler fareye göre:** Material'in 48 piksellik dokunma payı Windows'ta yok (`MaterialTapTargetSize.shrinkWrap`); düğme çizildiği boyda tıklanır.

## Riskler

- Testlerin bir kısmı Windows düzeninde `NavigationRail`'i arıyor; yeni bölmeye göre güncellenir.
- Ekran görüntüleri (Microsoft Store) yeniden çekilir.
