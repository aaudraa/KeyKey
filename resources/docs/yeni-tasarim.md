# Yeni tasarım

KeyKey'in görünüşünün ve kullanımının baştan tasarlanması. Faz 4, dal `faz/4-yeni-tasarim`. Çizimler [`resources/design/yeni-tasarim/`](../design/yeni-tasarim/) altında: tuvalde açılan HTML dosyaları. Renkleri, ölçüleri ve metinleri bu belgedekilerle aynıdır; ikisi çelişirse bu belge geçerlidir.

## Neden

Proje sahibinin sözleri:

- Düğmelerde "2020'den kalma bir tasarım var".
- "Uygulamaya bir girince nereye bakıyorum dedirtiyor."
- Beğendiği uygulamalarda "uygulamada durasın geliyor" ve "nereye baktığını anlıyorsun". Örnek olarak Google Play'in ve YouTube'un koyu temadaki "Siz" sekmelerini gösterdi.
- Alt menü, iOS'taki güncel Instagram'da olduğu gibi hap biçiminde olmalı.
- "Şu anki temaya kılıf giydirmek değil, sıfırdan bir tasarım." Görünüş de, kullanım (ergonomi) de değişebilir.

Bugünkü arayüzde gözün tutunacağı bir yer yok:

- Her ekran, aynı kartlardan oluşan tek bir liste. Baş harfler hep aynı çerçeveli dairenin içinde.
- 44 puntoluk, eğik ve büyük harfli ekran başlığı içerikle yarışıyor.
- Alt menüde hangi sekmede olunduğu zor seçiliyor.
- Listelerin üstünde süzgeç çipleri (Favoriler, İş, Kişisel) sıra sıra duruyor.
- Ana düğme turuncu ve alçak. İkincil düğmeler çerçeveli. Hepsi aynı ağırlıkta görünüyor.

## Hedefler

1. **Her ekranda tek odak.** Açılan ekran nereye bakılacağını söyler: ana sayfada selamlama ve durum kartı, öteki ekranlarda başlıklı bölümler.
2. **Sık yapılan işler başparmağın altında.** Kopyalama, ekleme ve kilidi açma düğmeleri ekranın altındadır.
3. **Kayıtlar bir bakışta ayırt edilir.** Her kaydın kendine ait bir rengi vardır.
4. **Nerede olunduğu her an belli.** Etkin sekme menüde merceğiyle, ekranda büyük başlığıyla belli olur.
5. **Bugünkü özelliklerin hepsi yerinde kalır.** Hiçbiri kaybolmaz, hiçbirine ulaşmak zorlaşmaz.
6. **Tek görsel dil.** Açık ve koyu temada, Android'de ve Windows'ta aynı görünüm.

## Hedef olmayanlar

- Şunlar değişmez: kriptografi, kasa biçimi, yedek ve senkron dosyaları, otomatik doldurma ve passkey akışları. Eklenen tek yeni veri [son kullanılanlar](#son-kullanılanlar) listesidir.
- Üç parça dışında yeni özellik eklenmez: [ana sayfa](#ana-sayfa), bütün türlerde [arama](#arama) ve + panelindeki parola üretici kısayolu.
- Otomatik doldurma ve passkey pencerelerinin akışı aynı kalır, yalnızca görünümleri yenilenir.
- Tablet için ayrı bir düzen yapılmaz. Windows'un geniş penceresi bunun dışındadır.
- Mağaza açıklamaları bu fazda değişmez, yalnızca ekran görüntüleri yenilenir.

## Karşı hedefler

Aşağıdakilerden biri olursa uygulama çalışsa bile tasarım başarısız sayılır:

- **Ekranın üstünde yan yana hap ya da çip sırası.** "Tümü, Parolalar, Kartlar, Notlar" ya da "Favoriler, İş, Kişisel" gibi süzgeçler hiçbir ekranda üstte sıralanmaz. Proje sahibinin sözü: "asla istemiyorum".
- **Menüde yazı ya da menünün dışında yüzen bir düğme.** Proje sahibi menüyü tek parça ve yalnızca simgeli istedi: "her şey navbarın içine dahil edilsin", "isimlere gerek yok".
- Bugünkü bir özelliğe ulaşılamaması: çöp kutusu, parola raporu, klasörler, sıralama, toplu seçim, içe ve dışa aktarma.
- Erişilebilirliğin gerilemesi: 48 dp dokunma alanı, AA kontrast, TalkBack ve Ekran Okuyucusu sırası, büyük yazıda taşma.
- Turuncunun yayılması. Turuncu, arayüz öğesi olarak yalnızca üç yerde kullanılır: K logosu, "+" düğmesi ve 2FA halkası.
- Camın yayılması. Cam yalnızca alt menüde ve + panelinde kullanılır (proje sahibinin önceki kararı).
- Kasanın daha yavaş açılması ya da ana sayfanın kendiliğinden internete çıkması. Sızıntı kontrolü kendiliğinden çalışmaz.
- Güvenliğin gerilemesi: ekran koruması, pano, kilit ve 2FA ek onayı bugünkü gibi çalışır.

## Yaklaşımlar

1. **Ana sayfa ve tek bir Kasa sekmesi (A, seçilen).**
   - Uygulama bir özet ekranıyla açılır: selamlama, arama, kasa sağlığı, son kullanılanlar, 2FA kodları.
   - Parolalar, kartlar ve notlar tek bir Kasa sekmesinde başlıklı bölümler hâlinde durur.
   - Referans uygulamalara en yakın seçenek budur. Bedeli yeni bir ana sayfa yazmak ve sekme düzenini değiştirmek.
2. **Listeyle açılan Kasa (B).**
   - Uygulama doğrudan listeyle açılır. Listenin üstünde tür çipleri durur.
   - Kasa sağlığı ve yedek ayrı bir Güvenlik sekmesine gider.
   - İş daha az, ama ilk bakışta daha az şey söyler ve üstte çip sırası vardır. Proje sahibi A'yı seçti, B'deki çip sırasını kesin olarak reddetti.
3. **Bugünkü temayı giydirmek.**
   - İlk taslaktı: düğmeler, köşeler ve renkler değişir, düzen olduğu gibi kalır.
   - Proje sahibi istemedi: "kılıf giydirmek değil".

Proje sahibinin A'ya eklediği iki şart:

- Alt menü yüzen bir cam hap olacak, iOS'taki Instagram'daki gibi.
- Ekranların üstünde hap biçimli süzgeç sırası olmayacak.

Çizimleri gördükten sonra eklediği iki şart:

- Menü daha sade olacak: simgelerin altında ad yazmayacak, "+" de menünün dışında değil içinde duracak.
- Kilit ekranının üstü boş kalmayacak. İlk çizimde odak alttaydı, üstte ilgi çekici bir şey yoktu.

## Tasarım

### Renkler

Çizimler koyu temada yapıldı. Açık tema aynı rolleri kendi değerleriyle taşır.

| Rol | Koyu | Açık | Nerede |
|---|---|---|---|
| Zemin | `#121214` | `#F7F6F3` | Ekranın arkası |
| Yüzey | `#1C1C1F` | `#FFFFFF` | Grup kutusu, durum kartı |
| Yüzey 2 | `#26262A` | `#ECEBE7` | Arama ve metin kutusu, ikincil düğme, yuvarlak eylem |
| Mürekkep | `#F2F2F3` | `#161616` | Yazı; ana düğmenin dolgusu |
| Ana düğme yazısı | `#121214` | `#FFFFFF` | Mürekkep dolgunun üstü |
| Soluk | `#A6A6AD` | `#5E5E62` | Alt satır, etiket, etkin olmayan sekme |
| Çizgi | `rgba(255,255,255,.08)` | `rgba(0,0,0,.08)` | Satır ayracı |
| Seçim örtüsü | `rgba(255,255,255,.14)` | `rgba(0,0,0,.08)` | Üst çubuk düğmeleri |
| Marka | `#FF8A4C` | `#F26B1D` | K logosu, "+", 2FA halkası |
| Marka üstü | `#1A0D05` | `#1A0D05` | "+" simgesi |
| Sıcak ışık | `rgba(255,138,76,.30)` | `rgba(242,107,29,.18)` | Kök ekranların tepesindeki ışık |
| Hata / üstü | `#FF7B72` / `#2A0A08` | `#C9302C` / `#FFFFFF` | Tehlikeli düğme, hata yazısı |
| İyi | `#8EDDB4` | `#1E7A4C` | Durum kartı |
| Dikkat | `#FFC46B` | `#9A6400` | Durum kartı, uyarılar |
| Karartma | `rgba(0,0,0,.5)` | `rgba(0,0,0,.25)` | + panelinin arkası |

Cam yalnızca alt menüde ve + panelinde kullanılır:

| | Koyu | Açık |
|---|---|---|
| Menü dolgusu | `rgba(40,40,44,.58)` | `rgba(255,255,255,.66)` |
| Panel dolgusu | `rgba(34,34,38,.72)` | `rgba(255,255,255,.74)` |
| Mercek (etkin sekme) | `rgba(255,255,255,.16)` | `rgba(0,0,0,.07)` |
| Kenar | 1 px iç çizgi `rgba(255,255,255,.08)`, üstte 1 px parlaklık `rgba(255,255,255,.14)` | 1 px iç çizgi `rgba(0,0,0,.06)`, üstte 1 px parlaklık `rgba(255,255,255,.9)` |
| Gölge | `0 12 32 rgba(0,0,0,.5)` | `0 10 30 rgba(0,0,0,.14)` |
| Bulanıklık | Menüde sigma yaklaşık 20, panelde yaklaşık 30; renk doygunluğu artırılır | Aynı |

Kayıt renkleri sekiz tanedir. Her biri bir kutucuk zemini ve bir harf renginden oluşur:

| Renk | Koyu | Açık |
|---|---|---|
| Şeftali | `#3A2418` / `#FFB38A` | `#FFE4D4` / `#8A3A10` |
| Mavi | `#1B2A3F` / `#9CC3FF` | `#DCE8FF` / `#1D4E9E` |
| Yeşil | `#1C3326` / `#8EDDA6` | `#D9F2E1` / `#1E6B39` |
| Mor | `#2D2342` / `#C7A8FF` | `#EBE0FF` / `#5B3A9E` |
| Pembe | `#3A1F2C` / `#FFA8C9` | `#FFE0EC` / `#9C2A5A` |
| Camgöbeği | `#183236` / `#8FE0E6` | `#D6F2F4` / `#146A70` |
| Sarı | `#36301A` / `#FFE08A` | `#FFF1C7` / `#7A5A00` |
| Kırmızı | `#3B1E1E` / `#FFA3A3` | `#FFE0E0` / `#A12A2A` |

- **Renk seçimi:** her kaydın rengi kimliğinden kararlı biçimde seçilir. Kaydın adı değişse de rengi aynı kalır.
- **Kart yüzü:** kart yüzünün degradesi kartın renginin koyu ve canlı tonlarından oluşur. Örnekler: mavi `#22409E → #4F7FF0`, yeşil `#145A33 → #33A864`. Öteki renkler de aynı mantıkla kurulur. Kart yüzünde yazı her zaman beyazdır ve degradenin en açık noktasında bile 4.5:1 kontrastı geçer. Bu yüzden sarı ve camgöbeği gibi açık renklerde koyu tonlar seçilir; sarı bronza yaklaşır.
- **Ayrıntıdaki ışık:** kayıt ayrıntısının tepesindeki ışık kaydın renginden gelir. Mavi bir kayıtta koyu temada `rgba(120,170,255,.30)`, açık temada `rgba(60,120,230,.18)`.
- **Tepedeki sıcak ışık:** bir arayüz öğesi değil, zeminin parçasıdır. Turuncu kuralına ters düşmez.

### Yazı

- **Yazı tipi:** Figtree (SIL Open Font License), uygulamanın içine gömülür ve internetten indirilmez. 400, 500, 600, 700 ve 800 ağırlıkları eklenir.
- **Türkçe harfler:** ğ, ş, ı, İ, ç, ö ve ü'nün doğru çizildiği bir testle denetlenir.
- **Barlow Condensed:** eğik, büyük harfli başlıklarla birlikte kaldırılır. Yazı tipi dosyası, lisans girdisi, ilgili metin ve testleri de gider.

| Rol | Boyut / satır | Ağırlık | Örnek |
|---|---|---|---|
| Kök ekran başlığı | 32 / 40, harf aralığı -0.4 | 700 | "İyi akşamlar", "Kasa" |
| Kilit başlığı | 30 / 38 | 700 | "Tekrar hoş geldin" |
| Ayrıntı başlığı | 28 / 36 | 700 | Kaydın adı |
| Bölüm başlığı | 20 / 26 | 700 | "Son kullanılanlar" |
| Kart başlığı | 16-17 | 700 | "Kasa sağlığı iyi" |
| Satır başlığı | 16 | 600 (ayarlarda 500) | "Banka" |
| Gövde | 15-16 | 400 | |
| Alt satır, etiket | 13-13.5 | 400-500 | "furkan@posta.example" |
| 2FA kodu | Ana sayfada 22, 2FA sekmesinde 26, ayrıntıda 28 | 700; rakamlar eşit genişlikte; harf aralığı 1.5; üçlü gruplar | "213 296" |

Başlıklar cümle düzeninde yazılır, yani yalnızca ilk harf büyüktür. En küçük yazı boyu 11'dir; bugünkü `KkMetrics.minFont` kuralı sürer.

### Şekiller ve ölçüler

- **Köşeler:**
  - Grup kutusu ve durum kartı 24, karo 20, kart yüzü 22.
  - Kutucuk avatar: 44'lükte 14, 40'lıkta 12, 88'likte 28.
  - + paneli 36, alt pencerenin üst köşeleri 28, metin kutusu 16.
  - Düğmeler ve arama kutusu tam yuvarlaktır (hap).
- **Boşluklar:** kenar boşluğu 16. Başlıklar 20 içeriden başlar. Bölümlerin arası 16-24.
- **Düğme boyları:** ekranın altındaki ana eylem 56, kartın içindeki düğme 48, küçük düğme 44. Görünen daire 44 olsa bile dokunma alanı en az 48'dir.
- **Satır boyları:** ayarlarda 56, kayıtlarda 64, 2FA'da 72.

### Bileşenler

#### Alt menü: yüzen cam hap

- **Biçim:** tek parça bir cam hap. İçinde yalnızca simgeler var, ad yazmaz; sekmenin adı ekranın büyük başlığında zaten yazıyor.
- **Konum ve ölçü:** ekranın ortasında, altından 24 artı sistem çubuğu kadar yukarıda yüzer. Ekranı boydan boya kaplamaz, içeriği kadar geniştir: beş yuva, her biri 56 × 48, iç boşluk 6. Toplam yaklaşık 292 × 60.
- **Sıra:** Ana sayfa, Kasa, "+", 2FA, Ayarlar. "+" ortadadır, YouTube'daki gibi.
- **Sekmeler:** 26'lık simgeler. Etkin sekmenin simgesi dolu ve mürekkep renginde; arkasında mercek denen, 56 × 48 boyunda açık renkli bir hap durur. Öteki sekmelerin simgesi çizgi, rengi soluktur.
- **Mercek:** sekme değişince yeni sekmeye kayar: yay eğrisiyle, yaklaşık 300 ms. Animasyonlar kapalıysa kaymadan anında yer değiştirir.
- **"+" düğmesi:** ortadaki yuvada, 44'lük marka renginde bir daire; içinde marka üstü renginde 22'lik artı. Menünün bir parçasıdır, ayrı yüzmez.
- **Adlar:** her simgenin bir ipucu vardır. Android'de uzun basınca, Windows'ta üzerine gelince adı görünür. Ekran okuyucu adları okur.
- **İçerik:** hapın altından kayarak geçer. Hapın arkasında, zeminden saydama giden 130 yüksekliğinde bir geçiş durur; böylece hapın altındaki yazı okunur kalır.
- **Kaydırma:** hap aşağı kaydırınca küçülmez. Instagram'ınki küçülüyor ve kullanıcılar bu yüzden yanlış yere dokunduklarından yakınıyor.
- **Klavye açıkken:** menü bugünkü gibi davranır.
- **Ayrıntı ekranlarında:** telefonda menü gizlenir, yerini ekranın eylem çubuğu alır.
- **Sürükleme (isteğe bağlı):** hapın üstünde yatay sürükleyerek sekme değiştirme. Yapılıp yapılmayacağı uygulayana kalır.

#### + paneli

- **Açılış:**
  - "+"ya dokununca ekran kararır ve alttan cam bir pencere açılır.
  - Pencere kenarlardan 8 içeride durur, köşeleri 36'dır; panel dolgusu ve sigma 30 bulanıklık taşır. Menünün üstüne açılır ve onu örter.
  - "+"dan büyüyerek, yay eğrisiyle açılır. Kapanışı hızlıdır.
- **Üst kısım:** tutamak, "Ne eklemek istiyorsun?" başlığı (22/700) ve kapat düğmesi.
- **Kutular:** 2×2 büyük kutu.

  | Kutu | Açıklama |
  |---|---|
  | Parola | Site ya da uygulama girişi |
  | 2FA kodu | QR, görsel ya da elle |
  | Kart | Banka ya da kredi kartı |
  | Not | Güvenli not |

  Her kutuda renkli bir dairenin içinde simge, ad (16/700) ve kısa açıklama (13, soluk) vardır. Kutular camın üstünde hafif bir dolgu taşır. Kutu yüksekliği 116, köşesi 24.
- **Parola üretici:** kutuların altında tam genişlikte ikincil düğme, "Güçlü parola üret". Parola üreticiyi tek başına açar; üretilen parola kopyalanabilir.
- **2FA kodu:** aynı pencerede ikinci sayfaya geçer ve şu yolları sunar:
  - QR kodu tara (kamera varsa)
  - Görselden
  - Panodaki görselden (Windows)
  - Elle gir
  - Dosyadan içe aktar

  Geri düğmesi ilk sayfaya döner. Bu iki adımlı akış bugün de var.
- **Kurallar:** kayıtlar yüklenmeden kutular etkisizdir (bugünkü gibi). Geri tuşu, kapat düğmesi ve karartılmış alana dokunmak paneli kapatır.

#### Üst çubuk

- **Kök ekranlarda:**
  - Solda başlık yer alır. Ana sayfada başlığın yerinde K logosu ve "KeyKey" yazısı durur.
  - Sağda, gerekiyorsa bir "⋮" menüsü, en sağda "Şimdi kilitle" düğmesi.
  - Düğmeler 44'lük dairedir, dolguları seçim örtüsüdür. Başlık içerikle birlikte kayar.
- **Alt ekranlarda:** solda geri düğmesi, sağda o ekranın düğmeleri, aynı daire biçiminde. Başlık ekranın içinde büyük yazılır; ayrıntı ekranında ortadadır.

#### Bölüm başlığı

- Başlık 20/26, ağırlık 700. Adın yanında soluk renkte sayı yazabilir ("Parolalar 8").
- Sağda "›" düğmesi varsa satırın tamamı dokunulabilirdir ve "Tümünü gör" diye okunur.

#### Karo

- **Boyut:** 104×88, köşe 20, kaydın renginde zemin.
- **İçerik:** ortada 34/800 baş harf. Kaydın uygulama simgesi biliniyorsa harfin yerinde simge durur. Karonun altında ad (14/600) ve soluk alt satır (12.5); ikisi de tek satır, sığmazsa üç noktayla biter.
- **Dizilim:** yatay listede kenarlardan 16, aralarda 12 boşluk. Son karo ekran kenarından taşar, böylece listenin kaydırılabildiği anlaşılır. En çok 10 karo gösterilir.

#### Kayıt satırı ve grup kutusu

- **Satır:** 64 yüksekliğinde.
  - Solda 44'lük kutucuk avatar: köşe 14, kaydın renginde, baş harf 19/800. Uygulama simgesi biliniyorsa harfin yerinde simge durur.
  - Ad 16/600. Altında 13.5'lik soluk satır: parolada kullanıcı adı, kartta son dört hane, notta ilk satır.
  - Sağda kopyala düğmesi: parolada parolayı, kartta numarayı kopyalar. Notlarda bu düğme yoktur.
- **Grup kutusu:** satırlar, yüzey renginde ve köşesi 24 olan grup kutularında durur. Ayraç avatarın sağından başlar.
- **Dokunma:** satıra dokununca ayrıntı açılır. Uzun basınca toplu seçim başlar (bugünkü gibi).

#### Kart yüzü

- **Boyut ve renk:** 236×140, köşe 22, kartın renginden degrade, yazı beyaz.
- **İçerik:** sol üstte kartın adı, sağ üstte altın renkli çip çizimi. Altta "•••• 1093" ve son kullanma tarihi.
- **Kullanım:** Kasa'da yatay bir liste hâlinde durur. Kart ayrıntısının tepesinde büyük boyda görünür. Bugünkü `card_face` bu görünüme geçer.

#### 2FA satırı

- **Satır:** 72 yüksekliğinde.
  - Solda 44'lük avatar.
  - Üstte "Ad · hesap" (13.5, soluk), altında kod: 26/700, rakamlar eşit genişlikte, üçlü gruplar hâlinde.
  - Sağda 36'lık, marka renginde halka: kodun kalan süresini gösterir.
- **Dokunma:** satıra dokununca kod kopyalanır.
- **Değişmeyenler:** son saniyelerdeki renk değişimi, HOTP ve Steam kodları bugünkü kurallarla çalışır.

#### Durum kartı

- **Görünüm:** yüzeyin üstünde, durum renginden hafif bir degrade. İyide yeşil, dikkatte sarı, kötüde kırmızı. Köşe 24, iç boşluk 16-18.
- **İçerik:**
  - Solda 40-44'lük renkli bir dairede simge.
  - Başlık 16-17/700, altında soluk satır.
  - İsteğe bağlı olarak sağda bir sayı, altta 6 yüksekliğinde bir ilerleme çubuğu ya da tek bir ana düğme.
- **Kural:** bir ekranda en çok bir durum kartı bulunur. Uyarılar (yedek hatırlatması, okunamayan kayıtlar) bu sınırın dışındadır.

#### Düğmeler

- **Ana:** mürekkep dolgu (koyu temada beyaz, açık temada siyah), üstünde ana düğme yazısı rengi, hap biçimi. Bir ekranda en çok bir tane bulunur.
- **İkincil:** yüzey 2 dolgu, mürekkep yazı.
- **Metin düğmesi:** dolgusuz, mürekkep ya da soluk yazı.
- **Tehlikeli:** hata renginde dolgu, hata üstü renginde yazı. "Sil" ve "Kalıcı olarak sil" gibi eylemler için.
- **Boylar ve dizilim:** 56, 48 ya da 44. Ekranın altındaki eylemler tam genişlikte ya da yan yana durur; yan yanaysa ikincil solda, ana sağda ve daha geniştir.
- **Çerçeveli düğme** artık kullanılmaz.

#### Yuvarlak eylem düğmesi

- 52'lik daire (yüzey 2), içinde 22'lik simge, altında ad (12.5/600). Toplam genişlik 72.
- İki ya da üç tane yan yana, ortalanmış durur.

#### Arama kutusu

- 52 yüksekliğinde, hap biçiminde, yüzey 2 dolgulu. Solda büyüteç simgesi.
- Yer tutucu "Kasada ara" ya da "12 kayıtta ara".
- Çerçevesi ve alt çizgisi yoktur.

#### Metin kutuları

- Yüzey 2 dolgu, köşe 16, alt çizgi yok.
- Formda kutunun çevresine ikinci bir kart çizilmez; kutu kendi dolgusuyla durur. Kart yalnızca metin kutusu olmayan içerik içindir (2FA'nın gelişmiş ayarları, bağlı uygulama ve bağlı giriş satırları).
- Etiket kutunun içinde durur, yazmaya başlayınca yukarı kayar.
- Odaklanınca 2 px mürekkep renginde çerçeve belirir. Hata yazısı altta, hata renginde.
- Gizli alanlarda gösterme ve parola üretme düğmeleri sağda durur (bugünkü gibi).

#### Anahtar

- 52×32.
- Açıkken iz mürekkep renginde, top ana düğme yazısı renginde.
- Kapalıyken iz yüzey 2, top soluk renkte.

#### Segment denetimi

- Tek bir hap içinde kayan seçili parça: zemin yüzey 2; seçili parça yüzey renginde ve gölgeli. Yazılar 14/600.
- Ayrı haplar yan yana dizilmez.
- Parola üreticide ve 2FA formunda kullanılır.

#### Alt pencere ve onay

- + paneli dışındaki bütün alt pencereler düz yüzeydir, cam kullanılmaz. Üst köşeleri 28'dir; üstte tutamak ve 20/700 başlık, eylemler en altta durur.
- Onay pencereleri (`showKkConfirm`) aynı biçimdedir: başlık, açıklama, tam genişlikte ana ya da tehlikeli düğme, altında "Vazgeç" metin düğmesi.

#### Bildirim

- Alt menünün üstünde yüzer, köşesi 20'dir.
- Koyu temada yükseltilmiş bir yüzeyde (`#2E2E33`) mürekkep renginde yazı; açık temada mürekkep zeminde beyaz yazı.

#### Boş durum

- Ortada 64'lük renkli bir dairede simge.
- Altında başlık (20/700), soluk bir açıklama ve tek bir ana düğme.

### Gezinme

- **Sekmeler:** sırasıyla Ana sayfa, Kasa, 2FA, Ayarlar. Kartlar ve Notlar sekmeleri kalkar, Kasa'nın içinde birer bölüm olur.
- **Açılış:** uygulama her açılışta Ana sayfa ile açılır; kasa yeni kurulduğunda da öyle. Uygulama açıkken kilitlendiyse, kilit açılınca kilitlenmeden önceki yere dönülür (bugünkü kural).
- **Etkin sekmeye dokunma:** bir üst ekrana döner. Kaydedilmemiş bir form varsa önce sorar (bugünkü kural).
- **Ayrıntı ekranları:** kart ve not ayrıntısı da Kasa sekmesinin altında açılır.
- **Adresler:** yeni adresler uygulayana kalır. Kilitten dönüş kuralı (`resumeLocationFor`) yeni adreslerle de bir kayda ya da sekmenin köküne döner.
- **Geri hareketi:** tahmini geri hareketi dahil bugünkü gibi çalışır.

### Ekranlar

#### Kilit ekranı

- **Üst yarı, kasa kadranı:** ekranın üst yarısını bir kasa kapağını andıran kadran doldurur.
  - 248'lik bir halka; çevresinde 72 çentik, her altıncısı uzun ve daha belirgin. Halkanın tepesinde mürekkep renginde küçük bir işaret.
  - Ortada 168'lik bir topuz: yüzey renginde, hafif kabarık ve gölgeli, kenarında ince tırtıklar. Topuzun ortasında turuncu K logosu, arkasında hafif bir ışık.
  - Sıcak ışık kadranın arkasında durur.
- **Kadranın altında:** "Tekrar hoş geldin" (30/38) ve soluk bir açıklama.
- **Kadranın hareketi:**
  - Parola yazıldıkça dış halka her karakterde bir çentik döner, kasanın şifresi çevriliyormuş gibi. Karakter silinince geri döner.
  - Kilit açılınca halka hızla döner, topuz büyüyerek ana sayfaya geçer.
  - Yanlış parolada halka başa sarar ve hafifçe sallanır.
  - "Animasyonları kaldır" açıkken kadran kıpırdamaz.
- **Alt kısım** (başparmağın yetiştiği yer):
  - Ana parola kutusu: hap biçiminde, 56 yüksekliğinde, gösterme düğmesiyle.
  - Altında parmak izi dairesi (56, yüzey 2; yalnızca parmak izi açıksa görünür) ve yanında geniş "Kasayı aç" ana düğmesi.
  - En altta "Parolamı unuttum" metin düğmesi.
- **Davranış:**
  - Parmak izi açıksa ekran açılınca istem kendiliğinden gelir (bugünkü gibi).
  - Windows'ta parmak izinin yerinde Windows Hello simgesi ve adı durur.
  - Yanlış denemelerden sonra bekleme süresi açıklamanın yerinde yazar.
  - Klavye açılınca alt kısım klavyenin üstüne çıkar. Yer kalmazsa kadran küçülür ve açıklama gizlenir.
  - Geniş pencerede (Windows) ekran ortada, en çok 420 genişliğinde tek sütundur.

#### Ana sayfa

Yukarıdan aşağıya:

1. **Üst satır:** K logosu ve "KeyKey" yazısı, sağda kilit düğmesi.
2. **Selamlama:** günün saatine göre değişir.

   | Saat | Selamlama |
   |---|---|
   | 05-11 | Günaydın |
   | 12-17 | İyi günler |
   | 18-22 | İyi akşamlar |
   | 23-04 | İyi geceler |

   Altında kasada ne olduğu yazar: "Kasanda 12 kayıt ve 8 2FA kodu var". Kayıt sayısına parolalar, kartlar ve notlar girer. Yalnızca bir tür varsa yalnızca o yazılır: "Kasanda 8 2FA kodu var". Çöp kutusundakiler sayılmaz. Sayılar çoğul biçim kurallarına uyar.
3. **Arama kutusu:** bkz. [Arama](#arama).
4. **Yedek hatırlatması:** bugün parolalar listesinin üstünde duran yedek uyarısı buraya taşınır. Dikkat renginde bir durum kartıdır; içinde "Yedekle" ana düğmesi ve kapatma düğmesi bulunur. Ne zaman çıkıp ne zaman kapandığı bugünkü kurallarla aynıdır.
5. **Kasa sağlığı kartı:** bkz. [Kasa sağlığı](#kasa-sağlığı). Dokununca parola raporu açılır.
6. **Son kullanılanlar:** en çok 10 karo, bkz. [Son kullanılanlar](#son-kullanılanlar). Karolarda yalnızca parolalar, kartlar ve notlar durur; 2FA hesapları kendi bölümündedir. Liste boşsa bölüm görünmez. Başlığında "›" yoktur.
7. **2FA kodları:**
   - En çok 3 satır gösterilir. Önce son kullanılan 2FA hesapları, kullanım sırasıyla; 3'e tamamlamak gerekirse 2FA listesinin sırasındaki ilk hesaplar eklenir.
   - Başlıktaki "›" 2FA sekmesine götürür. 2FA hesabı yoksa bölüm görünmez.
   - Ek onay açıksa kodların yerinde tek satırlık bir gizli durum görünür: "Kodlar gizli" yazısı ve "Göster" düğmesi. Kimlik doğrulanınca kodlar görünür. İzin 2FA sekmesiyle aynıdır ve oturum boyunca geçerlidir.

- **Kasa boşken** (ne kayıt ne 2FA hesabı var): kasa sağlığı kartının yerine bir hoş geldin kartı çıkar. Kartta "Parola ekle" ana düğmesi ve "Başka bir uygulamadan aktar" metin düğmesi bulunur; ikincisi Ayarlar'daki içe aktarmaya gider. Son kullanılanlar ve 2FA bölümleri görünmez.
- **Yalnızca 2FA hesabı varken:** kasa boş sayılmaz. Hoş geldin kartı çıkmaz, 2FA bölümü görünür. Parola olmadığı için kasa sağlığı kartı görünmez.
- **Tepedeki ışık:** kök ekranların hepsinin tepesinde sıcak ışık durur. Işık içerikle birlikte kayar: aşağı kaydırınca üstteki sabit başlık şeridi zeminle aynı renk olur, en üste dönünce ışık geri gelir (proje sahibi, 2026-12-05; YouTube'daki gibi). Işık ayrı katmanda durur ve yalnızca kaydırılır, kaydırırken yeniden çizilmez. Işık 14 saniyede bir tur yavaşça yana kayar, hafifçe genişleyip solar; fark edilir ama gözü yormaz (proje sahibi, 2026-12-13). Pil için saniyede 20 kare çizilir; animasyonlar kapalıyken, ekran arkadayken, uygulama arka plandayken ve ışık kaydırılıp ekrandan çıkınca durur.

#### Kasa

1. **Üst satır:** "Kasa" başlığı; sağda "⋮" menüsü (Parola raporu) ve kilit düğmesi.
2. **Arama kutusu:** bütün türlerde arar. Okunamayan kayıt varsa altında kötü durum renginde bir uyarı kartı çıkar. Metni bugünkü uyarıyla aynıdır; bugün bu uyarı parolalar listesinin üstünde duruyor.
3. **Favoriler:** en çok 10 karo. Daha fazla favori varsa başlıktaki "›" bütün favorileri, klasör ekranındaki gibi türlerine göre bölümler hâlinde açar. Favori yoksa bölüm görünmez.
4. **Parolalar** ve yanında sayısı: listenin sıralamasına göre ilk 5 satır. "›" tam listeyi açar.
5. **Kartlar** ve yanında sayısı: kart yüzleri yatay bir listede. "›" tam listeyi açar.
6. **Notlar** ve yanında sayısı: ilk 3 satır. "›" tam listeyi açar.
7. **Klasörler:** her klasör bir satırdır (klasör simgesi, ad, kayıt sayısı). Dokununca o klasördeki bütün türlerden kayıtlar açılır. Klasör yoksa bölüm görünmez.
8. **Çöp kutusu:** içinde silinmiş kayıt bulunan her tür için bir satır, sayısıyla birlikte ("Silinen parolalar · 3"). Satır o türün bugünkü çöp kutusunu açar. Çöp kutusu boşsa bölüm görünmez.

- Kaydı olmayan bir türün bölümü görünmez. Kasa tamamen boşsa "İlk kaydını ekle" boş durumu çıkar.

#### Tür listeleri ("Tümünü gör")

- Bugünkü liste ekranı yeni görünüme geçer:
  - Üstte geri düğmesi, başlık (Parolalar, Kartlar ya da Notlar) ve sayı.
  - Arama kutusu, yalnızca o türde arar.
  - "⋮" menüsü: Sırala (ada göre ya da son değişene göre), Klasör seç, Seç (toplu seçim), Parola raporu (yalnızca parolalarda), Çöp kutusu.
- **Klasör seçilince:** başlığın altında klasörün adı ("İş klasörü") ve yanında temizleme düğmesi görünür. Çip kullanılmaz.
- **Satırlar:** grup kutusunda durur. Uzun basınca toplu seçim başlar.

#### Klasör

- Başlık klasörün adıdır.
- Klasördeki parolalar, kartlar ve notlar türlerine göre bölümler hâlinde listelenir.

#### Kayıt ayrıntısı

- **Tepe:** kaydın renginden gelen ışık. Üst çubukta geri düğmesi ve "⋮" menüsü (Klasöre taşı, Çöp kutusuna taşı ve bugünkü öteki eylemler).
- **Kimlik:**
  - Ortada 88'lik kutucuk avatar (köşe 28). Kartlarda avatarın yerinde büyük kart yüzü durur.
  - Altında ad (28/36) ve soluk bir alt satır: parolada sitenin alan adı, kartta kartın türü.
- **Yuvarlak eylemler:**
  - Düzenle.
  - Favori: açıkken yıldız dolu görünür, dokunulunca açılır ya da kapanır.
  - Türe özgü bir eylem varsa üçüncü olarak o gelir; örneğin parolada adres varsa "Siteyi aç".
- **Alan kutusu:**
  - Her alan bir satırdır: etiket 13 ve soluk, değer 16. Sağda kopyala ya da göster düğmesi.
  - Kayda bağlı bir 2FA kodu varsa bu kutuda büyük (28/700) ve halkasıyla görünür.
  - Bugünkü öteki bölümler aşağıda, başlıklı grup kutularında durur: özel alanlar, passkey'ler, bağlı uygulamalar, parola geçmişi, not.
- **En alt:** ortada, soluk renkte klasör ve son değişiklik tarihi ("Kişisel klasöründe · 29 Kasım'da değişti").
- **Eylem çubuğu:**
  - Ekranın altında sabit durur, arkasında zemine doğru bir geçiş vardır.
  - Parolada ikincil "Kullanıcı adı" ve ana "Parolayı kopyala" düğmeleri; ana düğme daha geniştir.
  - Öteki türlerde de kural aynıdır: en sık kopyalanan alan ana düğme, ikinci sıradaki ikincil düğme olur.

#### 2FA

- **Üst satır:** "2FA" başlığı, "⋮" menüsü (Çöp kutusu ve bugünkü öteki eylemler) ve kilit düğmesi.
- **Arama:** arama kutusu kodları yerinde süzer. Altında "Koda dokun, kopyalansın." ipucu.
- **Liste:** tek bir grup kutusunda 2FA satırları, bugünkü sırayla. Okunamayan 2FA hesabı uyarısı bugünkü gibi listenin üstünde, kötü durum renginde bir uyarı kartı olarak durur.
- **Ek onay açıkken:** kodların yerinde bir durum kartı çıkar: göz simgesi, açıklama ve "Kodları göster" ana düğmesi.

#### Ayarlar

- **Üst satır:** "Ayarlar" başlığı ve kilit düğmesi.
- **Durum kartı:**
  - Başlık kasanın sağlığını değil, yedeğin ve senkronun durumunu söyler; sağlık ana sayfadadır. Her şey yolundaysa "Kasan yedekli", hiç yedek yoksa "Henüz yedek almadın", otomatik yedek ya da senkron hata verdiyse hatayı söyleyen bir başlık.
  - Senkron satırı: açıksa "Google Drive ile eşit · 2 dk önce" ya da WebDAV karşılığı, kapalıysa "Senkron kapalı".
  - Yedek satırı: "Son yedek 3 gün önce". Hiç yedek yoksa bu satırda yedeğin neden gerektiği kısaca yazar.
  - Tek ana düğme: "Yedekle".
  - Yedek yoksa ya da bir hata varsa kart dikkat rengine döner. Bugünkü yedek durum kartının (`BackupStatusCard`) mantığı kullanılır.
- **Gruplar:** bugünkü gruplar bugünkü sırayla durur: Güvenlik, Yedek ve aktarım, Cihazlar arası, Otomatik doldurma (yalnızca Android), Görünüm, Hakkında.
- **Satırlar:** 36'lık renkli bir karenin içinde simge, ad (16/500), sağda değer, "›" ya da anahtar.
- **Kural:** hiçbir ayar kalkmaz, yalnızca görünüm değişir.

#### Çizilmeyen ekranlar

Şu ekranlar çizilmedi, aşağıdaki kurallarla tasarlanır:

- Tanıtım ve koşullar.
- Kurulum: yeni parola ve kurtarma anahtarı adımları.
- Kurtarma, yeni parola, kullanılamıyor, geri yükleme.
- Senkron ekranları.
- Parola değiştirme, yeni kurtarma anahtarı, lisanslar.
- Parola raporu, çöp kutuları.
- Düzenleme formları: parola, kart, not, 2FA.
- QR tarayıcı, içe aktarma ekranları, parola üretici.
- Otomatik doldurma ve passkey pencereleri.

Kurallar:

- **Görsel dil:** renkler, yazılar ve bileşenler bu belgedekilerin aynısıdır.
- **Başlık:** 28-32/700, cümle düzeninde.
- **Ana eylem:** ekranın altında, tek bir ana düğme.
- **İçerik:** başlıklı grup kutularında. Üstte çip sırası olmaz.
- **Cam:** yalnızca alt menüde ve + panelinde.
- **Tanıtım çizimi** (`intro_art`) yeni hap menüyü gösterecek biçimde yeniden çizilir.
- **Kurtarma anahtarı uyarısı** (`RecoveryWarningCard`) kötü durum renginde bir durum kartı olur.
- **Otomatik doldurma pencereleri** düz yüzeyli alt pencerelerdir; içlerindeki satırlar kayıt satırı biçimindedir.

#### Geniş pencere (Windows)

- **Menü:** alt menünün yerinde, solda dikey ve yüzen bir cam hap durur: kenardan 16 içeride, dikeyde ortada. Sıra ve görünüm telefondakiyle aynıdır: yalnızca simgeler, ortada "+", etkin sekmenin arkasında mercek. Adlar fareyle üzerine gelince ipucu olarak görünür.
- **Kasa:** liste ile ayrıntı bugünkü gibi yan yana durur. Solda Kasa ekranı ya da açılan tür listesi, sağda ayrıntı.
- **Ana sayfa:** ortada, en çok 720 genişliğinde tek sütun. İki sütun denemek uygulayana kalır.
- **Klavye kısayolları** bugünkü gibi çalışır. Örneğin Ctrl+F arama kutusuna gider.

### Son kullanılanlar

- **Kullanım sayılanlar:**
  - Kaydın ayrıntısını açmak.
  - Bir alanını kopyalamak: kullanıcı adı, parola, kart numarası, not ya da 2FA kodu.
  - Kaydın sitesini açmak.
  - Kaydı otomatik doldurmayla doldurmak (Android).
  - Bir parolaya bağlı 2FA kodunu kopyalamak, ayrıntıdan ya da otomatik doldurmanın ardından. Bu durumda hem parola hem 2FA hesabı kullanılmış sayılır.
- **Liste:** en yeni kullanım en başta durur ve aynı kayıt bir kez yer alır. Parolalar, kartlar ve notlardan en çok 20, 2FA hesaplarından ayrıca en çok 10 kayıt tutulur; böylece sık kopyalanan kodlar parolaları listeden itmez. Kaydın türü kaydın kendisinden okunur. Çöp kutusundaki ve silinmiş kayıtlar gösterilmez.
- **Saklama:**
  - Yalnızca bu cihazda, kasanın içinde şifreli durur: yalnızca bu cihaza ait sırların tutulduğu var olan tabloda (`device_secrets`), `son-kullanilanlar` adlı tek satırda. Masaüstündeki Drive yenileme belirteci de bu tabloda duruyor.
  - İçerik kayıt kimlikleri ve kullanım zamanlarıdır. Kasa anahtarından türetilen cihaz sırrı anahtarıyla şifrelenir (`DeviceSecretCipher`, XChaCha20-Poly1305). Ek doğrulama verisinde kasa kimliği ve satırın adı bulunur, böylece başka bir verinin ya da başka bir kasanın yerine konamaz.
- **Yedek, senkron ve ayar kaydı dışında kalır.** Ayar kaydına konmamasının iki nedeni var: her kopyalama ayar kaydını değiştirir ve otomatik yedeği tetiklerdi; ayrıca yedek biçimi değişmek zorunda kalırdı.
- **Silinme:** kasa yedekten ya da senkrondan değiştirildiğinde ya da kasa silindiğinde liste de silinir. İçerik çözülemezse liste boş sayılır ve üstüne yazılır.
- **Şema:** değişmez; tablo şema 3'ten beri var.
- **Ayar:** ilk sürümde listeyi kapatma ayarı yoktur.

### Kasa sağlığı

- **Kaynak:** parola raporundaki zayıf ve tekrar eden parolalar. Çöp kutusundaki parolalar sayılmaz.
- **Puan:** sorunsuz parola sayısı ÷ parola sayısı × 100, yuvarlanır.

  | Puan | Durum | Renk | Başlık |
  |---|---|---|---|
  | 80 ve üstü | İyi | Yeşil | "Kasa sağlığı iyi" |
  | 50-79 | Orta | Sarı | "Kasa sağlığı orta" |
  | 50'nin altı | Kötü | Kırmızı | "Kasa sağlığı zayıf" |

- **Kartın içeriği:** alt satırda "2 zayıf · 1 tekrar eden" ya da "Sorun yok". Sağda puan, altta puan kadar dolu bir çubuk.
- **Parola yoksa** kart görünmez.
- **İnternet:** sızıntı kontrolü kendiliğinden çalışmaz; ana sayfa internete çıkmaz.
- **Hız:** hesap ağırsa ilk kare çizildikten sonra arka planda yapılır. Hesap sürerken kartta bir yer tutucu görünür. Kasanın açılışı bu hesabı beklemez.

### Arama

- **Ana sayfa ve Kasa:** aynı arama kutusu kullanılır. Yazmaya başlayınca ekrandaki bölümlerin yerini sonuçlar alır.
- **Sonuçlar:** türlere göre başlıklı gruplarda gösterilir: Parolalar, Kartlar, Notlar. Ana sayfada 2FA kodları da aranır.
- **Eşleştirme:** bugünkü arama eşleştirmesi kullanılır; büyük-küçük harf ve Türkçe harf farkları yok sayılır.
- **Çıkış:** kutu boşalınca ya da geri tuşuna basılınca bölümler geri gelir.
- **2FA sekmesi:** oradaki arama bugünkü gibi kodları yerinde süzer.

### Hareket

- Bugünkü süreler (`KkMotion`) ve testleri olduğu gibi kalır.
- Yeni hareketler:
  - Merceğin sekmeler arasında kayması.
  - + panelinin "+"dan büyüyerek açılması.
  - Bölümlerin ekrana girerken sırayla belirmesi (`KkEntrance`).
  - Kilit ekranındaki kadranın dönüşü (bkz. [Kilit ekranı](#kilit-ekranı)).
- "Animasyonları kaldır" açıkken bunların hepsi anında olur.

### Erişilebilirlik

- **Dokunma alanı:** her öğede en az 48 dp.
- **Kontrast:** bütün renk çiftlerinde AA düzeyi: yazıda 4.5:1, öğede 3:1. Kayıt renkleri ve durum renkleri de dahildir; bir testle denetlenir.
- **Okunan adlar:**
  - Simge düğmelerinin hepsinin bir adı vardır.
  - Menü sekmeleri "sekme, 1/4, seçili" gibi okunur. Menüde yazı olmadığı için her simgenin bir ipucu vardır: Android'de uzun basınca, Windows'ta üzerine gelince adı görünür.
  - Kilit ekranındaki kadran süstür; ekran okuyucu onu atlar.
  - Karolar ve kart yüzleri tam adlarıyla okunur.
  - 2FA satırının okunuşu bugünkü gibi kalır.
- **Büyük yazı (%200):** hiçbir yerde taşma olmaz. Karolar uzar, satırlar yükselir. Menüde yazı olmadığı için menü büyük yazıdan etkilenmez.
- **Okuma sırası:** TalkBack ve Ekran Okuyucusu önce üst çubuğu, sonra içeriği, en son menüyü okur.

### Dokunulacak yerler

Planı yazacak olana yol göstermek için:

- **Tema ve ortak bileşenler:**
  - `lib/app/theme.dart`, `lib/app/ui/kk_glass.dart`, `kk_metrics.dart`
  - `kk_bars.dart`, `kk_card.dart`, `kk_section.dart`, `record_avatar.dart`
  - `kk_sheet.dart`, `kk_menu.dart`, `kk_form.dart`, `kk_switch.dart`, `kk_snack.dart`
  - `glass_nav_bar.dart`, `add_panel.dart`
- **Kabuk ve yönlendirme:** `lib/app/app_shell.dart`, `lib/app/router.dart`, `kk_split_view.dart`.
- **Ekranlar:** `lib/features/*/presentation/` altındaki bütün ekranlar. Otomatik doldurma ve passkey pencerelerinin kendi uygulama kökleri de yeni temayı almalı.
- **Yeni parçalar:**
  - Ana sayfa ekranı.
  - Son kullanılanların deposu (`device_secrets`, `VaultStore.readDeviceSecret`/`writeDeviceSecret`) ve `application` katmanında bir denetleyici.
  - Kopyalama, doldurma ve ayrıntı açma noktalarında kullanım kaydı.
- **Yazı tipi:** `pubspec.yaml`, `resources/assets/fonts/`, `lib/app/licenses.dart`, lisans ekranı.

## Güvenlik

- **Değişmeyenler:** kripto, anahtarlar, kasa biçimi, yedek ve senkron dosyaları, pano davranışı, otomatik kilit, ekran koruması (`FLAG_SECURE`, `WDA_EXCLUDEFROMCAPTURE`), 2FA ek onayı.
- **Ana sayfa:**
  - Kasa açılır açılmaz son kullanılan kayıtların adlarını ve en çok üç 2FA kodunu gösterir.
  - Ek onay açıksa kodlar gizli gelir.
  - Ek onay kapalıyken görünen kodlar bugün 2FA sekmesinde de görünen kodlardır; yeni bir açık değildir.
- **Cam:** bulanıklık yalnızca uygulamanın kendi içeriğine uygulanır, dışarıya bir şey sızdırmaz.
- **Kilit kadranı:** dönüşü yalnızca yazılan karakter sayısını yansıtır. Parola kutusundaki noktalar bunu zaten gösteriyor, yeni bir bilgi sızmaz.
- **Güvenlik tasarımı belgesi:** [güvenlik tasarımı](guvenlik-tasarimi.md) belgesinin Depolama bölümüne `son-kullanilanlar` cihaz sırrı eklenir. İçerik şifrelidir; şifresiz kalanlar yalnızca satırın var olup olmadığı ve dosyanın en son ne zaman yazıldığıdır.

## Sürüm

- **Sürüm numarası:** 1.16.0, Android'de ve Windows'ta.
- **Yayın sırası:** 1.16.0 hazır olunca Play'in kapalı test kanalına ve Microsoft Store'a çıkar. Play'in herkese açılması bu sürümü beklemez, bu sürüm yüzünden ertelenmez de; açıldığı gün hangi sürüm güncelse o yayına girer. Faz PR'larının sırası değişmez: 1 → 2 → 3 → 4. (2026-12-05'te PR'lar Play'i beklemeden birleşti; bkz. yol haritası, Akış.)
- **Uyumluluk:** yedek ve senkron biçimi değişmez. Eski sürümler yeni yedekleri açmaya devam eder; biri 1.15, öteki 1.16 kullanan iki cihaz eşitlenmeyi sürdürür.
- **Veritabanı:** şema değişmez (3). 1.15'e dönülürse son kullanılanlar satırı kullanılmadan durur.

## Testler

- **Değişecek testler:**
  - Tema: yeni roller ve kontrast.
  - Turuncu kuralı: izinli dosyalar aynı kalır, ana düğme artık turuncu değil.
  - Başlıklar: Barlow yerine Figtree.
  - Lisanslar, alt menü, + paneli, geniş pencere ve ekran testleri.
  - Uçtan uca testlerin bulucuları.
- **Yeni testler:**
  - **Çip yasağı:** `lib/` içinde `FilterChip`, `ChoiceChip` ve `InputChip` kullanılmaz.
  - **Menü:** beş yuva, ortada "+"; görünür yazı yok; her simgenin ipucu ve ekran okuyucu adı var.
  - **Cam sınırı:** `BackdropFilter` yalnızca alt menünün, + panelinin ve onların ortak cam bileşeninin dosyalarında bulunur.
  - **Son kullanılanlar:**
    - Şifreleme.
    - 20 ve 10 kayıt sınırları, aynı kaydın tekrarlanmaması, bağlı kodda iki kaydın da sayılması.
    - Silinen ve çöpteki kayıtların gizlenmesi.
    - Kasa değişince listenin silinmesi.
    - Yedekte ve senkron dosyasında bulunmaması.
  - **Ana sayfa:** selamlamanın saat sınırları, kasa satırı, sağlık puanı ve eşikleri, 2FA seçim kuralı, boş kasa, yalnızca 2FA hesabı olan kasa, ek onay.
  - **Arama:** sonuçların türlere göre gruplanması.
  - **Yazı tipi:** Türkçe harflerin Figtree ile kutu olmadan çizilmesi.
- **Denemeler:** uçtan uca testler emülatörlerde ve Windows'ta koşar. En sonda proje sahibinin telefonunda denenir.

## Belgeler ve görseller

- **Yenilenecek görseller:**
  - Play ekran görüntüleri: Türkçe ve İngilizce, yedişer tane.
  - Microsoft Store ekran görüntüleri.
  - Kılavuz görselleri: `resources/design/kilavuz/`.
  - README görselleri.
- **Güncellenecek belgeler:**
  - Kullanım kılavuzu (sekmeler değişti).
  - Değişiklik günlüğü.
  - Yol haritası.
  - Güvenlik tasarımı.

## Proje sahibine sorulmadan verilen kararlar

Proje sahibinin seçtikleri yukarıda kendi sözleriyle geçiyor: A yönü, yüzen hap menü, üstte çip sırası olmaması, mürekkep renginde ana düğme, adsız ve "+"yı içine alan menü, üstü boş kalmayan kilit ekranı. Aşağıdakiler belge yazılırken ona sorulmadan verildi; her biri değiştirilebilir.

- Menü ekranı boydan boya kaplamaz, içeriği kadar geniştir; aşağı kaydırınca küçülmez.
- "+" menünün ortasında, YouTube'daki gibi; küçük turuncu bir daire olarak durur.
- Kilit ekranının üstünü bir kasa kadranı doldurur ve parola yazıldıkça döner. Parola kutusu başparmak için altta kalır.
- Telefonda ayrıntı ekranlarında menü gizlenir, yerini eylem çubuğu alır.
- Kasa sağlığı kartının rengi duruma göre değişir: yeşil, sarı ya da kırmızı. Turuncu logoya, "+" düğmesine ve 2FA halkasına kalır.
- Açık temanın zemini sıcak bir kırık beyazdır (`#F7F6F3`).
- Yazı tipi Figtree olur; Barlow Condensed ve eğik, büyük harfli başlıklar kalkar.
- Her kayıt sekiz renkten birini kimliğine göre alır.
- + panelinde "Güçlü parola üret" kısayolu bulunur.
- Ana sayfada ve Kasa'da arama bütün türlerde arar, sonuçları türlere göre gruplar.
- [Son kullanılanlar](#son-kullanılanlar) yalnızca bu cihazda, şifreli tutulur. Yedeğe ve senkrona girmez, kapatma ayarı yoktur.
- [Kasa sağlığı](#kasa-sağlığı) puanı ve eşikleri: 80 ve 50.
- Yalnızca 2FA hesabı olan bir kasa boş sayılmaz.
- Ayarlar'daki kartın başlığı kasanın sağlığını değil, yedeği ve senkronu anlatır ("Kasan yedekli"). Böylece ana sayfadaki sağlık kartıyla çelişmez.
- Okunamayan kayıt uyarısı parolalar listesinden Kasa sekmesine geçer.
- Uygulama her açılışta ana sayfayla açılır.
- 1.16.0 hazır olunca Play'in kapalı test kanalına ve Microsoft Store'a çıkar; Play'in herkese açılması onu beklemez.
- Son kullanılanlar yeni bir tabloya değil, var olan cihaz sırları tablosuna yazılır; şema artmaz (plan yazılırken verildi).

## Uygulayana kalanlar

- **Kod yapısı:** bileşenlerin adları ve nasıl bölüneceği.
- **Adresler:** rota adresleri ([gezinmedeki](#gezinme) kurallara uyarak).
- **Simgeler:** simge seti. Bugünkü Material simgelerinin yuvarlak türleri sürebilir.
- **Hareket:** eğriler ve süreler, `KkMotion` içinde.
- **Türe göre eylemler:** yuvarlak eylemler ve alttaki eylem çubuğu, bu belgedeki ilkelere uyarak.
- **Geniş pencere:** ana sayfanın sütun düzeni; + panelinin nerede açılacağı; Ctrl+N gibi kısayolların ana sayfadaki karşılığı.
- **Metinler:** boş durum ve ipucu metinlerinin son hâli; İngilizce metinler.
- **Kayıt rengi:** rengi kimlikten seçen karma işlevi.
- **Sürükleme:** menüde yatay sürüklemeyle sekme değiştirme (isteğe bağlı).
