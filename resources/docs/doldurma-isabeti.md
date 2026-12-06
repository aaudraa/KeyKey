# Otomatik doldurma isabeti

Faz 6'nın tasarımı. Durum: proje sahibi yaklaşımı onayladı, telefonda tanı yapıldı (2026-12-06; bulgular [aşağıda](#1-tanı-bulguları)); kod yazıldı ([plan](../planlar/2026-12-06-faz-6-doldurma-isabeti.md)), son incelemeden, emülatörden (Android 17 ve 11, Chrome) ve proje sahibinin telefonundan geçti (2026-12-06); yayın 1.18.0'ı bekliyor. Takip: #25.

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
- **Boş şerit:** Tanıda yeniden üretilemedi (aşağıda). İlk tahmin, Android'in yazı yazılınca öneriyi gizlemesi ve Samsung klavyesinin şeridi boş bırakmasıydı; denemede klavye kelime önerilerine düzgün döndü, tahmin tutmadı.

## Hedefler

- Mesaj, yorum, yanıt, arama ve not kutularında hiç öneri çıkmaz.
- Gerçek giriş, kayıt ve ödeme formlarında öneri bugünkü gibi çıkar.
- KeyKey bu kutulara hiç yanıt vermediği için klavye şeridini de tutmaz.
- Yanlış yerde çıkan öneriyi kullanıcı tek dokunuşla o uygulama için kapatabilir ve Ayarlar'dan geri açabilir.
- Gerçek uygulamalardan alınan alan örnekleri testlere girer; aynı hata geri gelemez.

## Hedef değil

- Alanları cihazda öğrenen bir model (Google'ın yaptığı gibi).
- Tarayıcılarda site site engelleme; engel uygulama düzeyindedir.
- Alanlarını Android'e bildirmeyen ekranlara (HoYoLAB'ın girişi gibi) klavye ya da erişilebilirlik servisiyle yazmak. Proje sahibi KeyKey klavyesini istemedi (2026-12-06); erişilebilirlik servisi gizlilik sözüne aykırı.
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

### 1. Tanı bulguları

2026-12-06, proje sahibinin telefonu: Samsung Galaxy S20 FE (SM-G780G), Android 13, Samsung klavyesi, koyu tema. Ayrı paket adlı geçici bir derleme (`io.github.aaudraa.keykey.tani`) her istekte alanların özelliklerini logcat'e yazdı (değerler değil); Android'in otomatik doldurma kayıtları da açıktı. Derleme depoya girmedi, deneme bitince kaldırıldı.

| Uygulama, kutu | Sınıf, kimlik | İpucu yazısı | `inputType` | KeyKey'in kararı |
|---|---|---|---|---|
| TikTok, gönderinin altındaki mesaj kutusu | `EditText`, kimlik yok | "<ad> adlı kullanıcıya mesaj gönder..." | `0x24001` (çok satır) | **kullanıcı adı, öneri çıktı** |
| TikTok, sohbet | `EditText`, kimlik yok | "Mesaj..." | `0x24001` | yok |
| TikTok, yorum | `EditText`, `es8` | "Yorum ekleyin..." | `0x20001` (çok satır) | yok |
| Instagram, yorum yanıtı | `AutoCompleteTextView`, `reply_bar_edittext` | "<ad>'e yanıt ver" | `0x2c001` (çok satır) | yok |
| Instagram, DM | `AutoCompleteTextView`, `row_thread_composer_edittext` | "Mesaj...", "Yanıt ver..." | `0xac001`, `0x2c001` | yok |
| Instagram, hikâye yanıtı | `EditText`, `reply_message` | "<ad>'e mesaj gönder…" | `0xc001` (tek satır) | yok |
| YouTube Music, arama | `EditText`, `search_edit_text` | "Aramak için yazın" | `0xb1` (süzgeç) | yok |
| Samsung Mesajlar, alıcı | `AutoCompleteTextView`, `recipients_editor_to` | "Alıcı" | `0x100b1` | yok |
| WhatsApp, Firefox, Play Store | | | | yok |
| HoYoLAB 4.25.1, giriş | iki `EditText` (biri parola) | | | **Android hiç sormadı** |

Çıkanlar:

- Yanlış karar, ipucu yazısında karşı tarafın adının ve "kullanıcı" sözcüğünün geçtiği kutudan geldi. İpucu yazısı uygulamanın dilinde ve içinde başka insanların adları var: "kullanıcı", "mail", "user" geçen bir ad Instagram'ın yanıt kutularını da aynı hataya düşürür.
- Sohbet ve yorum kutularının hepsi çok satırlı, biri hariç: Instagram'ın hikâye yanıtı tek satır. Bu yüzden 2. ve 3. kural birlikte gerekli.
- Kutuya harf yazılınca Android öneriyi gizledi (`Send inline response: 0`) ve Samsung klavyesi kelime önerilerine döndü; harf silinince öneri geri geldi. Boş şerit bu yoldan çıkmıyor.
- Boş şerit ne tanı derlemesiyle ne de deneme sonunda gerçek KeyKey'le yeniden üretilebildi. KeyKey bir kutuya yanıt vermeyince Android Samsung'un öneri servisine (`com.samsung.android.smartsuggestions`, "augmented autofill") de soruyor; şerit oradan da gelmiş olabilir. KeyKey bu kutulara artık hiç yanıt vermeyeceği için KeyKey'den gelen her şerit kalkar; 1.18.0'dan sonra da çıkarsa kaynak Samsung'un servisidir ve aynı yolla bakılır.
- HoYoLAB'ın giriş ekranı hâlâ alanlarını bildirmiyor; değişen bir şey yok.

### 2. Kesin "hayır" işaretleri

Aşağıdakilerden biri olan kutu hiçbir zaman giriş, parola ya da kart alanı sayılmaz. Bu denetim geliştiricinin verdiği autofill ipuçlarından da önce gelir, çünkü yanlış ipucu veren uygulamalar var:

- `inputType`'ta klavyenin çok satırlı yazma modu (`TYPE_TEXT_FLAG_IME_MULTI_LINE`) ya da çok satırla birlikte cümle başı büyük harf veya otomatik düzeltme (`TYPE_TEXT_FLAG_MULTI_LINE` ile `TYPE_TEXT_FLAG_CAP_SENTENCES` ya da `TYPE_TEXT_FLAG_AUTO_CORRECT`). Yalnızca `TYPE_TEXT_FLAG_MULTI_LINE` kesin "hayır" değil, kanıtı zayıflatır: `inputType` verilmemiş `EditText`'in varsayılanı `0x20001`'dir ve eski uygulamaların giriş kutuları böyle (son incelemenin bulgusu);
- metin türü kısa ya da uzun mesaj (`TYPE_TEXT_VARIATION_SHORT_MESSAGE`, `TYPE_TEXT_VARIATION_LONG_MESSAGE`), e-posta konusu, posta adresi ya da süzgeç (`TYPE_TEXT_VARIATION_FILTER`);
- kutu zengin içerik kabul ediyor (`receiveContentMimeTypes` boş değil: GIF, çıkartma, görsel); web kutularında bakılmaz, çünkü işaret sayfayı taşıyan görünümden gelebilir;
- web'de `input` dışındaki etiketler (bugün de böyle).

### 3. Tek başına duran kutu ancak güçlü kanıtla

Kanıt ikiye ayrılır:

- **Güçlü:** geliştiricinin autofill ipucu; parola ya da e-posta giriş türü (`inputType`, HTML `type`); HTML `autocomplete`; kutunun **kimliğinde** geçen sözcük (Android'de `idEntry`, web'de `name` ve `id`). Kimliği geliştirici koyar ve uygulamanın diline ya da ekrandaki insanların adlarına göre değişmez.
- **Zayıf:** yalnızca **görünen yazıda** geçen sözcük (Android'de ipucu yazısı, web'de `placeholder`). Bu yazı uygulamanın dilinde ve içinde başka insanların adları olabilir; TikTok'taki yanlış karar buradan geldi.

Zayıf kanıtla bulunan kullanıcı adı, parola ve yeni parola ancak aynı çerçevede güçlü kanıtlı bir parola ya da yeni parola kutusu varsa kalır. "Parolanın hemen önündeki metin kutusu" tahmini de yalnızca böyle bir parola kutusu varken yapılır. Güçlü kanıtlı tek bir kullanıcı adı kutusu (iki adımlı girişin ilk adımı) bugünkü gibi öneri alır.

Bedeli: kimliği ve ipucu olmayan, e-posta klavyesi kullanmayan bir uygulamanın iki adımlı girişinin ilk adımında öneri çıkmaz; o adımdaki kullanıcı adı kaydetmeye de taşınmaz, kaydetme ekranında elle yazılır. Parola adımında öneri yine çıkar.

### 4. Sözcükler kelime olarak aranır

- Kimlik ve ipucu yazısı kelimelere bölünür (`_`, `-`, `.`, boşluk, büyük harf geçişleri). Bir sözcük ancak bir kelimenin başında tutar: "şifreniz" "şifre"yi tutar, "kullanicilar_listesi" içindeki "ara" ya da "yorumlar" içindeki bir parça tutmaz. Ayırıcısız kimlikler (`etusername`) bu kuralla kaçabilir; parola kutusunun yanında "önceki metin kutusu" tahmini onları yine yakalar. Kesin kural planda testlerle belirlenir.
- Olumsuz sözcükler sözcükle tahmini tümden kapatır: mesaj, message, yorum, comment, yanıt, reply, cevap, açıklama, caption, bio, not, note, ara, arama, search, kupon, coupon, promo, iban, tutar, amount, hesapla, adres, address, konu, subject (son liste planda testlerle kesinleşir).
- Olumsuz sözcükler kutunun parola türünde olmasını ezmez: "Şifre (not: en az 8 karakter)" diyen parola kutusu yine parola kutusudur.
- Anlamı belirsiz sözcükler ("hesap", "account", "müşteri", "customer") kimlikte geçse de zayıf kanıttır: para gönderme ekranındaki "hesap numarası" kutusu, yanında parola kutusu olmadıkça öneri almaz; bankanın "müşteri numarası ve şifre" girişinde ise parola kutusu olduğu için alır.

### 5. Yazı yazılınca öneri

Değişmez. Gerçek giriş kutusunda yazı yazılınca Android öneriyi gizliyor, klavye kendi önerilerine dönüyor; kutu boşalınca öneri geri geliyor. Tanıda bu doğru çalıştı. Önerinin hep görünmesini sağlayan bir süzgeç (ilk tasarımdaki fikir) gereksiz.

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
- Emülatörde: uzun basma penceresi, doldurma penceresindeki bağlantı, Ayarlar listesi; örnek giriş uygulamasında öneri hâlâ çıkıyor.
- Proje sahibinin telefonunda: TikTok ve Instagram'da öneri yok, klavye şeridi serbest; Instagram'ın ve bir bankanın girişinde öneri var; "Bu uygulamada önerme" ve geri alma. 2026-12-06'da ayrı paket adlı bir deneme derlemesiyle (`io.github.aaudraa.keykey.deneme`, Samsung klavyesi, Android 13) hepsi geçti; derleme deneme bitince kaldırıldı.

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
- Son incelemeden sonra (2026-12-06): yalnızca çok satırlı kutu kesin "hayır" değil, zayıf kanıt; olumsuz sözcükler birleşik kelimede değil tek kelimede aranır ("TC Kimlik No / Telefon" "note" sanılıyordu); yalnızca görünen yazıdaki olumsuz sözcük kimlikteki güçlü kanıtı kapatmaz.
