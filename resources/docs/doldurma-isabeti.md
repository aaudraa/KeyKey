# Otomatik doldurma isabeti

Faz 6'nın tasarımı. Durum: proje sahibi yaklaşımı onayladı (2026-12-06), tanı bulguları bekleniyor. Takip: #25.

## Neden

Proje sahibi 2026-12-06'da telefonunda (Samsung, Android 13) iki şey buldu:

1. **TikTok mesajlarında** yazarken "KeyKey ile doldur" önerisi çıkıyor.
2. **Instagram'da bir şeye yanıt verirken** klavyenin üst şeridinde bir öneri çıkıyor ama içi boş; klavyenin üst kısmı (kelime önerileri, araç çubuğu) kullanılamıyor.

Öneri yalnızca giriş ve ödeme formlarında çıkmalı. Mesaj, yorum ve arama kutularında çıkan öneri işe yaramaz, klavyeyi kapatır ve KeyKey'i rahatsız edici gösterir. İki bulgu da aynı kökten gelir: KeyKey bir kutunun giriş kutusu olup olmadığını fazla gevşek tahmin ediyor.

## Bugün nasıl çalışıyor

- Android, odaklanılan her otomatik doldurmaya açık kutuda servise sorar (`onFillRequest`). Servis bütün ekranın alanlarını çözümler (`StructureParser`, `FieldClassifier`, `FormParser`) ve giriş ya da kart alanı bulursa değer taşımayan kilitli bir öneri döndürür.
- Android bir öneriyi yalnızca önerinin kapsadığı kutuda gösterir. TikTok'ta öneri çıktığına göre mesaj kutusunun kendisi kullanıcı adı ya da parola sayılmış.
- Sınıflandırmanın gevşek yerleri:
  - **Sözcükler parça olarak aranıyor.** Kutunun kimliğinde ya da ipucu yazısında "kullanıcı", "hesap", "kimlik", "mail", "user", "account", "login" geçmesi yetiyor. "hesaplama", "hesap numarası" (havale ekranı) ve "kullanıcı ara" da tutar.
  - **Yanında parola kutusu olmayan kutu da kullanıcı adı sayılabiliyor** (iki adımlı girişler için). Sohbet ekranında parola kutusu olmadığı halde sözcük tahmini tek başına yetiyor.
  - **Olumsuz işaretlere bakılmıyor.** Çok satırlı kutu, klavyeye "mesaj" türünde olduğunu bildiren kutu ya da GIF ve çıkartma kabul eden kutu giriş kutusu olamaz, ama bunlar denetlenmiyor.
- **Boş şerit:** Öneri değer taşımadığı ve kimlik doğrulama istediği için Android, kutuda yazı varsa öneriyi süzüp gizliyor. Instagram'da yoruma "Yanıtla" denince kutu `@kullanıcıadı ` ile dolu açılıyor; öneri gizleniyor ama Samsung klavyesi şeridi yine ayırıp boş bırakıyor. Bu, tanıyla doğrulanacak bir tahmin. Öteki olasılıklar: koyu temada yazı renginin zeminle aynı olması ya da şeridin kesilmesi.

## Hedefler

- Mesaj, yorum, yanıt, arama ve not kutularında hiç öneri çıkmaz.
- Gerçek giriş, kayıt ve ödeme formlarında öneri bugünkü gibi çıkar.
- KeyKey'in önerisi klavye şeridini hiçbir zaman boş tutmaz.
- Yanlış yerde çıkan öneriyi kullanıcı tek dokunuşla o uygulama için kapatabilir ve Ayarlar'dan geri açabilir.
- Gerçek uygulamalardan alınan alan örnekleri testlere girer; aynı hata geri gelemez.

## Hedef değil

- Alanları cihazda öğrenen bir model (Google'ın yaptığı gibi).
- Tarayıcılarda site site engelleme; engel uygulama düzeyindedir.
- Alanlarını Android'e bildirmeyen ekranlar (Compose ile yazılmış bazı girişler) ve Samsung Internet; bunlar değişmez.
- Tek kullanımlık kod (OTP) alanlarını doldurmak.

## Başarısızlık sayılır

- Bugün öneri alan bir giriş formu, aşağıdaki "tek başına duran kutu" bedeli dışında öneri almamaya başlarsa.
- Servis kasaya dokunursa ya da engel listesi kasadan bir şey okumayı gerektirirse.
- Sabit bir uygulama listesiyle (Instagram, TikTok...) yamanırsa: bu uygulamaların kendi giriş ekranlarında öneri gerekir.

## Kısıtlar

- Servis kasaya hiç dokunmaz ([güvenlik tasarımı](guvenlik-tasarimi.md#otomatik-doldurma)); engel listesi de kasanın dışında durmalı.
- minSdk 30. `ViewNode.getReceiveContentMimeTypes()` Android 12'de (API 31) geldi; Android 11'de bu işaret yoktur.
- Klavyeler farklı davranır: Gboard ve Samsung klavyesi satır içi öneriyi farklı gösterir, uzun basmayı farklı ele alır.

## Yaklaşımlar

- **A. Kuralları sıkılaştırmak, olumsuz işaretler ve kullanıcının engeli (seçilen).** Kutunun kendi özelliklerine bakar, bilinmeyen uygulamalarda da çalışır. Bedeli, ipucu vermeyen az sayıdaki uygulamanın iki adımlı girişinin ilk adımında önerinin çıkmaması.
- **B. Sosyal uygulamaları elle listelemek.** Kırılgan; listede olmayan sohbet uygulamalarına yetmez ve o uygulamaların kendi giriş ekranlarında öneriyi öldürür. Reddedildi.
- **C. Yalnızca parola kutusu olan ekranlarda önermek.** En basit ve en güvenli yol, ama iki adımlı girişlerin (Google, Microsoft, birçok banka) ilk adımını tümden kaybeder. A'nın "güçlü kanıt" istisnası bunun yumuşatılmış hali. Reddedildi.

## Tasarım

### 1. Önce tanı (telefon)

Kodu değiştirmeden önce TikTok'taki ve Instagram'daki kutuların gerçekte ne bildirdiği görülür.

- Geçici bir tanı derlemesi: ayrı paket adı (`io.github.aaudraa.keykey.tani`), proje sahibinin KeyKey'ine ve kasasına dokunmaz. Servis her istekte alanların özelliklerini logcat'e yazar: sınıf adı, kimlik (`idEntry`), ipucu yazısı, `inputType`, geliştirici ipuçları, HTML etiketi ve nitelikleri, `receiveContentMimeTypes`, odak, kutunun dolu olup olmadığı (içeriği değil), KeyKey'in kararı; ayrıca klavyenin satır içi öneri isteyip istemediği.
- Gezilecek yerler: TikTok mesajları ve yorumları, Instagram DM, yorum ve yorum yanıtı, hikâye yanıtı; karşılaştırma için Instagram'ın ve bir bankanın giriş ekranı, Chrome'da bir giriş sayfası. Klavye ve tema da not edilir.
- Tanı derlemesi depoya girmez. Bulgular (değerler olmadan) birim testlerine örnek olarak girer. Bitince servis yeniden KeyKey'e döndürülür, tanı derlemesi kaldırılır.
- Bulgu bu tasarımla çelişirse plan yazılmadan önce bu belge güncellenir.

### 2. Kesin "hayır" işaretleri

Aşağıdakilerden biri olan kutu hiçbir zaman giriş, parola ya da kart alanı sayılmaz. Bu denetim geliştiricinin verdiği autofill ipuçlarından da önce gelir, çünkü yanlış ipucu veren uygulamalar var:

- `inputType`'ta çok satır (`TYPE_TEXT_FLAG_MULTI_LINE`, `TYPE_TEXT_FLAG_IME_MULTI_LINE`);
- metin türü kısa ya da uzun mesaj (`TYPE_TEXT_VARIATION_SHORT_MESSAGE`, `TYPE_TEXT_VARIATION_LONG_MESSAGE`), e-posta konusu, posta adresi ya da süzgeç (`TYPE_TEXT_VARIATION_FILTER`);
- kutu zengin içerik kabul ediyor (`receiveContentMimeTypes` boş değil: GIF, çıkartma, görsel);
- web'de `input` dışındaki etiketler (bugün de böyle).

### 3. Tek başına duran kutu ancak güçlü kanıtla

Aynı çerçevede parola ya da yeni parola kutusu yoksa bir kutu yalnızca şu durumlarda kullanıcı adı sayılır:

- geliştirici ipucu kullanıcı adı ya da e-posta diyor (`username`, `emailAddress`, `newUsername`...);
- klavye türü e-posta (`TYPE_TEXT_VARIATION_EMAIL_ADDRESS`, `WEB_EMAIL_ADDRESS`);
- web'de `type="email"` ya da `autocomplete` `username`/`email`.

Sözcükle tahmin ("kullanıcı", "e-posta", "TC kimlik"...) ve "parolanın hemen önündeki metin kutusu" tahmini yalnızca ekranda parola kutusu varken kullanılır. Bedeli: ipucu vermeyen ve e-posta klavyesi kullanmayan bir uygulamanın iki adımlı girişinin ilk adımında öneri çıkmaz. Parola adımında yine çıkar; kullanıcı adı KeyKey'den kopyalanabilir.

### 4. Sözcükler kelime olarak aranır

- Kimlik ve ipucu yazısı kelimelere bölünür (`_`, `-`, `.`, boşluk, büyük harf geçişleri). Bir sözcük ancak bir kelimenin başında tutar: "şifreniz" "şifre"yi tutar, "kullanicilar_listesi" içindeki "ara" ya da "yorumlar" içindeki bir parça tutmaz. Ayırıcısız kimlikler (`etusername`) bu kuralla kaçabilir; parola kutusunun yanında "önceki metin kutusu" tahmini onları yine yakalar. Kesin kural planda testlerle belirlenir.
- Olumsuz sözcükler sözcükle tahmini tümden kapatır: mesaj, message, yorum, comment, yanıt, reply, cevap, açıklama, caption, bio, not, note, ara, arama, search, kupon, coupon, promo, iban, tutar, amount, hesapla, adres, address, konu, subject (son liste planda testlerle kesinleşir).
- Anlamı belirsiz "hesap" ve "account" tek başına kullanıcı adı kanıtı sayılmaz; ancak parola kutusunun yanındaki "önceki metin kutusu" tahminini destekler.

### 5. Şerit hiçbir zaman boş kalmaz

Öneri, yazılan metne göre süzülmez: önerinin kapsadığı her kutuya her metni tutan bir süzgeç verilir (`Field.Builder.setFilter`, Android 12 ve öncesinde `Dataset.Builder.setValue(id, null, pattern)`). Gerçek giriş kutusunda yazı yazılsa da "KeyKey ile doldur" yerinde kalır; Android onu gizleyip şeridi boş bırakmaz. Kart önerisi için de aynısı geçerli. Bu davranış emülatörde Gboard ile, proje sahibinin telefonunda Samsung klavyesiyle denenir.

### 6. "Bu uygulamada önerme"

- **Nereden:**
  - Klavye şeridindeki öneriye uzun basınca (satır içi önerinin "attribution" niyeti) bugün KeyKey açılıyor. Bunun yerine, kasa açılmadan küçük bir pencere açılır: "KeyKey <uygulama adı> uygulamasında doldurma önermesin mi?" [Önerme] [Vazgeç].
  - Öneriye dokunulunca açılan doldurma penceresinde, kilit adımında da "Bu uygulamada önerme" bağlantısı bulunur; uzun basmayı desteklemeyen klavyeler ve açılır liste için.
  - Ayarlar > Otomatik doldurma > "Önerilmeyen uygulamalar": uygulama simgesi ve adıyla liste; satırdan kaldırınca öneri geri gelir. Liste boşsa satır görünmez.
- **Etkisi:** Listedeki uygulamada KeyKey ne doldurma önerir ne kaydetmeyi; `IgnoredPackages` gibi hiç yanıt vermez. Güvenilen bir tarayıcı da listeye eklenebilir; pencere "Bu tarayıcıdaki bütün sitelerde önermez" der.
- **Saklama:** Yalnızca paket adları, uygulamanın kendi alanındaki düz bir dosyada (Android `SharedPreferences`), kasanın dışında; servis kasaya dokunmadan okur. Cihaza özeldir: yedeğe ve senkrona girmez. Güvenlik tasarımına "cihazda şifresiz tutulanlar" arasına eklenir (hangi uygulamaların engellendiği, uygulamanın kendi alanında; kök erişimi olmayan başka uygulama okuyamaz).

### 7. Testler ve deneme

- Tanının bulguları JVM birim testlerinde örnek alanlar olur: TikTok ve Instagram kutuları öneri almaz; bugünkü giriş formu testleri aynen geçer.
- Yeni testler: olumsuz işaret geliştirici ipucunu ezer; tek başına duran kutu yalnızca güçlü kanıtla kullanıcı adı; kelime sınırı; olumsuz sözcükler; engel listesindeki uygulamaya yanıt yok.
- Emülatörde: örnek giriş uygulamasında yazı yazılınca öneri kaybolmuyor; uzun basma penceresi; Ayarlar listesi.
- Proje sahibinin telefonunda: TikTok ve Instagram'da öneri yok, klavye şeridi serbest; Instagram'ın ve bir bankanın girişinde öneri var; "Bu uygulamada önerme" ve geri alma.

### 8. Sürüm

Yayımlanmamış 1.17.1 düzeltmeleriyle birlikte tek yayın: **1.18.0** (yeni bir ayar geldiği için yama değil, küçük sürüm). Play, GitHub ve Microsoft Store birlikte; Microsoft Store 1.17.0'ı onaylamadan yayımlanmaz. Doldurma yalnızca Android'de; Windows'a yalnızca öteki düzeltmeler gider.

## Kurucuya kalanlar

- Olumsuz sözcük listesinin son hali ve kelime bölme kuralının ayrıntısı (testlerle).
- Uzun basma penceresinin hangi etkinlikte açılacağı (doldurma etkinliğinin yeni bir kipi ya da ayrı hafif bir etkinlik).
- Engel listesinin Dart ile Kotlin arasındaki köprüsü (mevcut Pigeon API'lerine eklenir).

## Proje sahibine sorulmadan verilen kararlar

- Sürüm adı 1.18.0 (proje sahibi "1.17.2" demişti; 1.17.1 hiç yayımlanmadığı ve yeni bir ayar geldiği için anlamsal sürümlemede 1.18.0).
- Engel uygulama düzeyinde; tarayıcıda site düzeyinde değil.
- Engellenen uygulamada kaydetme önerisi de kapanır.
- Engel listesi yedeğe ve senkrona girmez.
