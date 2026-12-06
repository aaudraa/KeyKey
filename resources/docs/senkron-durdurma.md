# Senkronu öteki cihazlarda durdurmak

Sürüm 1.17.0 (Faz 5). İlgili belgeler: [senkron](senkron.md), [Google Drive senkronu](google-drive.md), [güvenlik tasarımı](guvenlik-tasarimi.md#senkron).

## Neden

Proje sahibi 2026-12-05'te iki şeyi denedi:

- Bir cihazda **Senkronu kapat** dedi; öteki cihaz eşitlemeye devam etti.
- Cihaz listesinde öteki cihazı **Kaldır** ile çıkardı; o cihaz bir sonraki eşitlemede dosyasını yeniden yükledi ve eşitlemeye devam etti.

İkisi de bugünkü tasarıma uygundu: kapatmak yalnızca o cihazın ayarını siler, kaldırmak yalnızca öteki cihazın dosyasını siler. Proje sahibinin beklediği ise öteki cihazın gerçekten durması. İstek (proje sahibinin cevabı "ikisi de"):

1. **Kaldır** öteki cihazı durdursun.
2. **Senkronu kapat** penceresinde "bütün cihazlarda kapat" seçeneği olsun.
3. İkisinde de kullanıcıya sorulsun: öteki cihazdaki veriler silinsin mi, korunsun mu. Gerekçe (proje sahibi): cihaz zorla alınmış olabilir; verinin silinebilmesi daha güvenli.

## Hedefler

- Kaldırılan cihaz bir sonraki eşitlemesinde senkronunu kendisi kapatır, dosyasını yeniden yüklemez, Windows'ta saklanan Google iznini siler.
- "Bütün cihazlarda kapat" seçilince öteki bütün cihazlar bir sonraki eşitlemelerinde aynı şekilde kapanır.
- Google Drive'da da WebDAV'da da, Android'de de Windows'ta da aynı davranış.
- Kullanıcı isterse durdurulan cihazdaki kasa da silinir.
- Durdurulan cihaz neden durduğunu söyler.

## Hedef olmayanlar

- **Gerçek iptal değil.** Kasası hiç açılmayan (eşitleme yapmayan) cihaz notu görmez. Çalınan bir cihazın erişimini kesin kesmenin yolu değişmiyor: Google hesabından KeyKey'in iznini kaldırmak ya da WebDAV'da o cihazın uygulama parolasını iptal etmek. Pencereler bunu söylemeye devam eder.
- Kasa anahtarını değiştirmek.
- Kullanıcının seçtiği klasördeki otomatik yedekleri silmek: uygulamanın dışındadırlar ve şifrelidirler.
- 1.16 ve öncesini durdurmak: eski sürümler notu tanımaz ve eşitlemeye devam eder.

## Anti-hedefler

- Sunucunun ya da Google'ın sahte bir notla cihazları durdurabilmesi.
- Kullanıcı "koru" dediyse durdurulan cihazın kayıtlarını kaybetmesi.
- Sunucunun eski, gerçek bir notu sonradan geri koyarak bir cihazı durdurabilmesi ya da verisini sildirebilmesi.
- Başka bir kasanın klasöründeki notun bu kasayı durdurması.

## Yaklaşımlar

| Yaklaşım | Artısı | Eksisi |
|---|---|---|
| **A. Klasöre şifreli "dur" notu** (seçilen) | Drive ve WebDAV'da, Android ve Windows'ta aynı; tek cihaz da hepsi de durdurulabilir; senkron dosyasının biçimi değişmez | Cihazın bir kez eşitleme yapması gerekir; eski sürümler notu tanımaz |
| B. Durma bilgisini senkron dosyalarının içine koymak | Yeni dosya yok | Dosya biçimi değişir (1.16 "güncelle" der); "hepsini kapat"ta dosyalar silindiği için bilgiyi taşıyacak dosya kalmaz |
| C. Google iznini uygulamadan iptal etmek | Kesin durdurur | Yalnızca Drive; tek cihaz seçilemez; öteki cihazlar düzgün kapanmaz, "Yeniden bağlan" hatası gösterir |

Proje sahibi A'yı seçti (2026-12-05).

## Tasarım

### Not dosyaları

Senkron klasöründe, senkron dosyalarının yanında:

- `keykey-dur-<cihaz>.keykey`: o cihaz kaldırıldı (`<cihaz>` 6 haneli onaltılık cihaz kimliği, senkron dosyasındakiyle aynı).
- `keykey-dur-hepsi.keykey`: senkron bütün cihazlarda kapatıldı.

Senkron dosyalarının ad deseni (`keykey-sync-<cihaz>.keykey`) bunlara uymaz; 1.16 ve öncesi notları görmezden gelir.

**Biçim:** sürüm baytı `1` ‖ 24 baytlık nonce ‖ XChaCha20-Poly1305 şifreli metni.

- **Anahtar:** kasa anahtarından HKDF-SHA256 ile, bağlam `keykey/v1/sync-stop` (kayıt anahtarından ve cihaz sırlarının anahtarından ayrı).
- **AD alanları:** `keykey/v1/sync-stop`, `vaultId`, dosya adı. Not başka bir kasaya ya da başka bir ada taşınamaz; başka kasanın notu açılmaz.
- **Düz metin** (JSON): `{"v":1,"by":"<notu yazan cihaz>","byName":"<cihaz adı ya da null>","at":<ms>,"wipe":<true|false>,"targets":{"<cihaz>":<ms>,…}}`.
  - `targets`: notun geçerli olduğu her cihaz için o cihazın klasördeki son senkron dosyasının oluşturulma zamanı (dosyanın şifreli içeriğindeki `createdAt`; o cihazın kendi saatiyle yazılmıştır). Kaldır'da tek cihaz, "hepsi"nde notu yazan cihazın o an okuyabildiği bütün öteki cihazlar.
  - `wipe`: kullanıcı "verileri sil" dediyse `true`.

Sunucu ve Google notu okuyamaz, uyduramaz, değiştiremez. Silebilir ya da saklayabilir; o zaman durma gecikir, kasa zarar görmez. Eski bir notu sonradan geri koyması da işe yaramaz ([aşağıda](#notun-tazeliği)).

### Notun tazeliği

Her cihaz senkronu açtığı anı kendi saatiyle bir **cihaz sırrı** olarak kaydeder (`senkron-acildi`; yedeğe ve senkron dosyasına girmez). Bir not, ancak `targets` içindeki o cihaza ait zaman bu andan sonraysa geçerlidir: yani not, cihazın bu açılıştan sonra yüklediği bir dosyayı görmüş biri tarafından yazılmıştır. İki zaman da aynı cihazın saatinden geldiği için cihazlar arası saat farkı önemsizdir.

- Senkron yeniden açılınca eski notlar kendiliğinden geçersiz olur; sunucu onları geri koysa da cihaz durmaz, veri silinmez.
- `targets` içinde olmayan cihaz (notu yazan cihazın o an göremediği ya da okuyamadığı): `hepsi` notunu yalnızca **durma** olarak uygular, `wipe` olsa bile kasasını silmez. Bunu da ancak notun yazılma anı (`at`) cihazın senkronu açtığı andan sonraysa yapar; böylece yeniden açtıktan sonra geri konan eski bir `hepsi` notu onu durdurmaz. Bu, tasarımdaki tek cihazlar arası saat karşılaştırmasıdır: `at` notu yazanın, açılış anı bu cihazın saatiyle yazılır. Bu cihazın saati ileriyse yeni bir not onu durdurmayabilir, geriyse geri konan eski bir not durdurabilir. İkisi de yalnızca durdurmayı etkiler; silme her zaman `targets` ile ve tek cihazın saatiyle karar verir.
- `senkron-acildi` sırrı olmayan cihaz (senkronu 1.17'den önce açılmış): zaman denetimi geçmiş sayılır. Aynı eşitleme, bir not durdurmadıysa, kendi dosyasını değişiklik olmasa da yeniden yükler ve sırrı bu dosyanın `createdAt` zamanıyla yazar; geçiş durumu ilk 1.17 eşitlemesinde kapanır. Aynı kasanın yedeğinden geri yükleme senkronu açık bırakıyorsa sır korunur (öteki cihaz sırları silinir); başka kasaya geçişte sır gider ve senkron da kapanır. Bilinen sınırlarda yazılır.

### Taşıyıcılar

Bugün WebDAV ve Drive istemcileri yalnızca `keykey-sync-` önekli dosyaları listeler; Drive istemcisi okuma, yazma ve silmede dosyayı da bu listeden bulur. Bu yüzden notlar görünmezdi: okuma "bulunamadı" der, silme hiçbir şey yapmaz, yazma her seferinde yeni bir kopya açardı. Listeleme `keykey-` önekine genişler (WebDAV'ın klasör listesi, Drive'ın `name contains` sorgusu ve testlerdeki sahte taşıyıcı). Hangi dosyanın ne olduğuna yine `SyncService` kendi ad desenleriyle karar verir; senkron dosyalarının deseni değişmez. [Senkron](senkron.md) ve [Google Drive](google-drive.md) belgelerindeki listeleme tarifi buna göre güncellenir.

### Kaldır

Cihaz listesinde başka bir cihaz için **Kaldır**:

1. Pencere iki seçenek sunar: **Cihazdaki verileri koru** (varsayılan) ve **Cihazdaki verileri sil**. "Sil" seçilince onay düğmesi kırmızı olur ve metin silinecekleri sayar.
2. `keykey-dur-<cihaz>.keykey` yazılır (`targets`: o cihazın dosyasının son `createdAt` değeri; servis bunu son eşitlemede okuduğu dosyadan bilir, bilmiyorsa dosyayı okuyup açar).
3. `keykey-sync-<cihaz>.keykey` silinir (bugünkü gibi).

Not yazılamazsa (ağ, izin) dosya da silinmez ve hata gösterilir; yarım iş kalmaz. Hedef cihazın dosyası açılamıyorsa (okunamayan, daha yeni sürüm) Kaldır yalnızca bugünkü gibi dosyayı siler ve pencere cihazın durdurulamayacağını söyler. Pencere metni yeni davranışı anlatır: cihaz bir sonraki eşitlemesinde senkronu kapatır (ve "sil" seçildiyse kasasını siler); hiç açılmayan bir cihazı kesin durdurmanın yolu (Google izni ya da uygulama parolası) aynen söylenir.

### Bütün cihazlarda kapat

**Senkronu kapat** penceresine "Bütün cihazlarda kapat" kutusu eklenir (varsayılan kapalı). İşaretlenince "dosyayı da sil" kutusu işaretli ve kilitli görünür ve Kaldır'daki iki seçenek (**öteki cihazlardaki verileri koru / sil**) çıkar. Onaylanınca:

1. Ayar silinir (bugünkü gibi; yeni eşitleme başlamaz) ve süren eşitleme beklenir.
2. Klasör okunur, öteki cihazların dosyaları açılıp `createdAt` değerleri alınır; `keykey-dur-hepsi.keykey` yazılır.
3. Klasördeki **bütün** senkron dosyaları (`keykey-sync-*.keykey`) ve cihaza özel notlar (`keykey-dur-<cihaz>.keykey`) silinir. Notu gören her cihaz zaten hiçbir şey okumadan duracağı için dosyaları okuyacak kimse kalmaz; hiç geri dönmeyen cihazların dosyaları da klasörde artık kalmaz. Tek ayrık: "koru" ile kapatılırken silme isteyen bir cihaz notu (bekleyen Kaldır+sil) kalır; yoksa o cihazın silinmesi isteği kaybolurdu.
4. Windows'ta saklanan Google izni silinir (bugünkü gibi).

Not yazılamazsa senkron bu cihazda yine kapanır, dosyalara dokunulmaz ve ileti öteki cihazlara haber verilemediğini söyler. Bir dosya silinemezse kapanma sürer; ileti bunu söyler.

Kayıtlar her cihazın kendi kasasında kalır. Kapatmadan hemen önce bir cihazda yapılıp henüz yüklenmemiş değişiklikler (ör. kapatan cihazın son 5 saniyedeki düzenlemesi, beklemedeki yükleme iptal edildiği için) öteki cihazlara geçmez; cihazlar arasında fark kalabilir. Pencere bunu kısaca söyler ("Her cihazdaki kayıtlar o cihazda kalır"). Kapatmadan önce son bir eşitleme yapılmaz: kullanıcı durdurmak istiyor ve dosyalar zaten silinecek.

### Eşitlemede not denetimi

Her eşitlemenin başında, listeleme sonrasında ve hiçbir şey indirilmeden:

1. Listede `keykey-dur-<bu cihaz>.keykey` ya da `keykey-dur-hepsi.keykey` varsa okunur ve açılır.
2. Açılamayan not (bozuk, başka kasanın, sürüm baytı bilinmeyen) görmezden gelinir; eşitleme normal sürer. Bu, bilinen sınırlarda yazılır.
3. Geçerli bir not varsa eşitleme hiçbir şey indirmeden, birleştirmeden ve yüklemeden durur. İki not da geçerliyse silme isteyen uygulanır (koru diyen eski bir Kaldır notu sonraki "hepsini sil"i gölgelemez). Cihaz sırasıyla:
   1. senkron ayarını siler (yeni eşitleme başlamaz),
   2. kendi senkron dosyasını ve kendisine ait `keykey-dur-<bu cihaz>.keykey` notunu siler (`hepsi` notu öteki cihazlar için kalır),
   3. Windows'ta saklanan Google iznini siler,
   4. durma bilgisini kaydeder ve gösterir.

   Not `wipe` ise ve cihaz `targets` içindeyse sıra şöyledir: kendi senkron dosyası silinir, "başka cihazdan silindi" bayrağı yazılır, kasa silinir ([aşağıda](#kasanın-silinmesi); ayar kasayla gider), sonra kendi notu ve Google izni silinir. Kasa silinemezse ayar ve not kalır, sonraki eşitleme yeniden dener. Not ayar silindikten sonra silinir: kasa o arada kilitlenip durma uygulanamazsa not yerinde kalır ve sonraki açılışta yeniden görülür.

   Dosya ya da not silinemezse yine durur; kalan dosya ya da not, kullanıcı senkronu yeniden açana ya da başka bir cihazdan **Kaldır** ya da "Bütün cihazlarda kapat" denene kadar klasörde kalır (bilinen sınır). Durduktan sonra cihaz klasöre bir daha bağlanmaz; temizlik için izin saklanmaz.

Not `wipe` değilse durdurulan cihazın kayıtlarına dokunulmaz. Durma bilerek "son bir kez birleştir" yapmaz.

Not denetimi yalnızca kasa açıkken yapılan eşitlemede çalışır (notu açmak için kasa anahtarı gerekir). Bu yüzden silme, cihaz kasayı açıp internete bağlandığında olur; ana parolayı bilen ve önce interneti kesen biri kasayı yine görür. Pencereler bunu söyler; kesin yol Google izni ya da uygulama parolasıdır.

### Kasanın silinmesi

Silme, cihazı ilk kurulum hâline döndürür:

- kasa veritabanının bütün tabloları (üst bilgi, kayıtlar ve ayarlar, silme kayıtları, parmak izi yuvası, cihaz sırları: Windows'taki Google izni, son kullanılanlar, `senkron-acildi`; hatalı parola sayacı) **tek bir işlemde** güvenli silmeyle (`secure_delete`) boşaltılır. Dosya silinmez: Android'de otomatik doldurma motoru aynı dosyayı açık tutabilir; üst bilgisi olmayan kasa her yerde "kurulmamış" sayılır,
- parmak izi (Android Keystore) ve Windows Hello anahtarı silinir,
- bellekteki oturum kapanır, uygulama kasa kurma ya da senkrondan kurma ekranına döner,
- kurulum ekranı "Bu cihazdaki kasa başka bir cihazdan silindi" der (kasa kalmadığı için bilgi kasa dışında, şifresiz ve içerik taşımadan, yalnızca bir bayrak olarak tutulur).

Kalanlar: kullanıcının seçtiği klasördeki otomatik yedekler, kullanım koşullarının kabulü ve tanıtımın görüldüğü bilgisi (kasa içeriği değildir). Android'in otomatik doldurma ve passkey hizmetleri kasayı okuyarak çalıştığı için kasa gidince boş döner.

Boşaltma tek işlem olduğu için yarıda kalmaz: ya hepsi silinir ya hiçbiri (o zaman not klasörde durduğundan sonraki eşitleme yeniden dener). Silme önce oturumu kapattığı için başarısız olursa kasa kilitli kalır; kilit ekranı "Senkron bir işlemi bitiremediği için kasa kilitlendi" der. İleti silmeyi anmaz: ekrana bakan kasanın sahibi olmayabilir ve silmenin açılışta yeniden deneneceğini öğrenip önce interneti kesmemeli. Silmeyle yarışan bir yazma (oturum kapanmadan önce başlamış bir kayıt ya da ayar yazımı) boşalan kasaya satır bırakabilir; bu satırlar eski anahtarla şifrelidir ve hiçbir yerde okunmaz, kasa yeniden kurulurken aynı işlemde silinir. Parmak izi ya da Windows Hello anahtarı işlemden sonra silinir; silinemezse sarılmış yuva gittiği için hiçbir şey açamaz. "Başka cihazdan silindi" bayrağı kasa dışında küçük bir dosyadadır (koşul kabulü gibi) ve yalnızca bilgi içindir; silmeden önce yazılır, kasa kurulunca silinir. Süreç silme bitmeden ölürse kasa yerinde kalır; açılışta kasa kuruluysa bayrak bayat sayılıp silinir.

### Durma bilgisi

Durma bilgisi (notu yazan cihazın adı ya da kimliği ve zaman) bir **cihaz sırrı** olarak kaydedilir (`senkron-durdu`; kasa anahtarından türetilmiş cihaz sırrı anahtarıyla şifreli, yedeğe ve senkron dosyasına girmez, [güvenlik tasarımı](guvenlik-tasarimi.md#depolama)). Ayarlara yeni alan eklenmez; böylece ayar kaydının ve yedeğin biçim sürümü değişmez.

- Durma anında uygulama öndeyse mevcut tek seferlik ileti yoluyla (kabuktaki kısa ileti) "Senkron <ad> cihazından kapatıldı" çıkar.
- Senkron ekranında, senkron kapalıyken kurulum formunun üstünde aynı cümle ve tarih durur; kasa kilitlenip açılsa da kalır.
- Bilgi, senkron yeniden açılınca ya da kullanıcı kapatınca (✕) silinir.

### Senkronu yeniden açmak

Bir cihaz bir klasörde senkronu açınca, kullanıcı onayladıktan sonra ve ayar yazılmadan önce klasördeki `keykey-dur-<bu cihaz>.keykey` ve `keykey-dur-hepsi.keykey` notlarını siler. Üç yolun üçünde de:

- **Senkronu aç** (WebDAV ya da Drive formu): klasör denetimi ve onaydan sonra, ayar yazılmadan önce.
- **Senkrondan kur** (yeni cihaz): kullanıcı onaylayıp kasa yazılmadan önce.
- **Katıl** (başka kasası olan cihaz): katılma onaylanıp kasa değiştirilmeden önce.

Ayar yazılınca ilk eşitleme kendiliğinden başladığı için silme ondan önce olmalı. Klasör denetiminde (`inspect`) silinmez: kullanıcı vazgeçerse geçerli bir `hepsi` notu boşuna silinmiş olurdu. Silme başarısız olursa açma durur ve hata gösterilir; yoksa yeni açılan cihaz ilk eşitlemesinde kendini hemen kapatırdı.

Bilinen sonuç: "hepsini kapat"tan sonra bir cihaz senkronu yeniden açarsa `hepsi` notu silinir; notu henüz görmemiş (o arada hiç eşitlememiş) bir cihaz kapanmadan eşitlemeye devam eder. Kullanıcı senkronu yeniden açtığı için bu kabul edilir. Burada saat karşılaştırması bilerek kullanılmaz: cihaz saatleri farklı olabilir (tek ayrık, yalnızca durduran hedef dışı cihaz kuralıdır; [Notun tazeliği](#notun-tazeliği)).

Açılan cihaz `senkron-acildi` sırrını ayar ya da kasa yazıldıktan hemen sonra, ilk eşitlemeden önce yazar.

### Arayüz metinleri

Türkçe ve İngilizce:

- Kaldır penceresi: cihazın bir sonraki eşitlemesinde senkronu kapatacağı; hiç açılmazsa kesin durdurma yolu.
- Senkronu kapat penceresi: "Bütün cihazlarda kapat" kutusu ve kısa açıklaması (öteki cihazlar bir sonraki eşitlemelerinde kapanır, kayıtları kendilerinde kalır).
- Durdurulan cihazda durum satırı ve ileti.
- Not yazılamadığında hata iletisi.

Kılavuzun senkron bölümü ve tanıtımdaki ilgili metinler yeni davranışa göre güncellenir.

### Güvenlik belgesi

Güvenlik tasarımının alt anahtar tablosuna `keykey/v1/sync-stop`, senkron bölümüne not dosyaları ve bilinen sınırlar (sunucu notu silebilir ya da saklayabilir; eşitleme yapmayan cihaz durmaz; 1.16 ve öncesi notu tanımaz) eklenir.

## Testler

- **Taşıyıcılar:** WebDAV ve Drive istemcileri `keykey-dur-*` dosyalarını listeler, okur, yazar (Drive'da var olanın üstüne, kopya açmadan) ve siler; ilgisiz dosyalar listelenmez.
- **Servis** (sahte taşıyıcıyla): Kaldır not yazar ve dosyayı siler; not yazılamazsa dosya silinmez. "Hepsini kapat" notu yazar, bütün senkron dosyalarını ve cihaz notlarını siler ("koru" ile kapatılırken silme isteyen cihaz notu kalır); not yazılamazsa dosyalara dokunmaz. İki not da geçerliyse silme isteyen uygulanır. Kendi notu ya da `hepsi` notu olan cihaz hiçbir şey indirmeden, birleştirmeden ve yüklemeden durur, dosyasını ve kendi notunu siler, `hepsi` notunu silmez. Başka kasanın, bozuk, bilinmeyen sürümlü ve başka cihaza ait not durdurmaz. Yeniden açma notları siler; silemezse açma durur.
- **Kontrolcü:** durunca ayar silinir, Google izni unutulur, durma bilgisi cihaz sırrına yazılır ve ileti doğru cihaz adını taşır; silmeler başarısız olsa da durur.
- **Açma yolları:** Senkronu aç, Senkrondan kur ve Katıl notları ayar ya da kasa yazılmadan önce siler; vazgeçilince silmez.
- **Arayüz:** Kaldır ve Senkronu kapat pencerelerinin yeni metinleri ve kutusu; "hepsi" seçilince dosya kutusunun kilitlenmesi; erişilebilirlik (ekran okuyucu etiketleri).
- **Kripto:** notun AD'si ve anahtarı; başka bağlamın anahtarıyla açılmaması.
- **Tazelik:** `targets` zamanı `senkron-acildi`'den önceyse not uygulanmaz (yeniden konan eski not); sonraysa uygulanır; sır yoksa uygulanır; `targets` dışındaki cihaz `wipe` notunda yalnızca durur.
- **Silme:** kasa veritabanı, cihaz sırları, parmak izi ve Windows Hello anahtarı gider; uygulama ilk kurulum ekranına döner ve "başka bir cihazdan silindi" der; boşaltma tek işlemdir (yarıda kalmaz); otomatik yedekler, koşul kabulü ve tanıtım bilgisi kalır.
- **Ayarlar:** bölüm başlıkları ve sırası tablodaki gibi; satırlar eksiksiz (her satır yeni yerinde bulunur); Windows'ta otomatik doldurma bölümü yok.
- **Gerçek cihaz:** telefon ve Windows arasında Drive'la iki senaryo (Kaldır, Bütün cihazlarda kapat), proje sahibiyle.

## Kurucuya bırakılanlar

- Notu okuyup yazan kodun yeri (senkron servisi ya da ayrı küçük bir sınıf); şifreleme cihaz sırlarının şifreleyicisiyle aynı kalıpta.
- Durmanın kontrolcüye nasıl iletileceği (ayrı bir sonuç türü ya da istisna).
- Metinlerin tam ifadesi (yukarıdaki anlamla, kısa).

## Proje sahibine sorulmadan verilen kararlar

Taze bir alt ajanın kurucu okumasından (2026-12-05) çıkan sorular, proje sahibinin "A ile devam et" onayına dayanarak şöyle kararlaştırıldı:

1. **Eski notun yeniden konması:** ilk taslakta bilinen sınırdı; proje sahibi uzaktan silmeyi isteyince kapatıldı. Not, hedef cihazın son dosyasının `createdAt` değerine bağlanır ve cihaz bunu kendi açılış anıyla karşılaştırır ([Notun tazeliği](#notun-tazeliği)); senkron dosyasının biçimi ve ayarlar değişmez.
2. **Durma bilgisi** ayarlarda değil cihaz sırrında saklanır; ayar ve yedek biçimi değişmez, kilitten sonra da görünür.
3. **Duran cihaz son bir birleştirme yapmaz**; "hepsini kapat" da kapatmadan önce eşitlemez. Fark kalabileceği pencerede söylenir.
4. **"Hepsini kapat" bütün senkron dosyalarını siler** (ilk taslakta her cihaz kendi dosyasını silecekti; notu gören hiçbir cihaz dosya okumadığı için gerekçesi yoktu).
5. **Duran cihaz silmeler başarısız olsa da durur**, temizlik için izin saklamaz; kalanlar bilinen sınır.
6. **Notlar açma onayından sonra, ayar ya da kasa yazılmadan önce silinir**; silinemezse açma durur.
7. **Taşıyıcıların listelemesi `keykey-` önekine genişler.**
8. **Uzaktan silmede varsayılan "koru"**; "sil" kırmızı onayla seçilir. Silme yalnızca `targets` içindeki cihazlarda olur; göremediği cihaz yalnızca durur.
9. **Silinen cihaz ilk kurulum hâline döner**; otomatik yedekler, koşul kabulü ve tanıtım bilgisi kalır.

## Ayarlar düzeni

Proje sahibinin isteğiyle (2026-12-05) Ayarlar ekranının bölümleri yeniden düzenlenir; görünüm (tema, bileşenler) değişmez, yalnızca başlıklar ve satırların yeri:

| Bölüm | Satırlar |
|---|---|
| (kart) | Kasan yedekli |
| Kilit | Ana parolayı değiştir · Yeni kurtarma anahtarı · Parmak iziyle (Windows Hello ile) aç · Arka planda kilitlenme · Şimdi kilitle |
| Gizlilik | 2FA kodlarını göstermeden önce doğrula · Gizli olmayan kutularda normal klavye |
| Otomatik doldurma (yalnızca Android) | Kurulum · Passkey · Chrome · Doldurduktan sonra 2FA kodunu kopyala · Uygulamanın sitesini internetten doğrula |
| Yedek | Geri yükle (ve yedek satırları) |
| Senkron | Cihazlar arası eşitleme |
| İçe ve dışa aktar | Parolaları içe aktar · 2FA içe aktar · Dışa aktar |
| Görünüm | Tema |
| Hakkında | Sürüm · Tanıtım · Kaynak · Sorun bildir · Koşullar · Gizlilik · Lisanslar |

Proje sahibi bu düzeni onayladı ("bu düzenle devam et"). Tanıtımdaki "Nerede ne var" ve kılavuzun ayar bölümleri yeni başlıklara göre güncellenir.
