# Senkronu öteki cihazlarda durdurmak

Sürüm 1.17.0 (Faz 5). İlgili belgeler: [senkron](senkron.md), [Google Drive senkronu](google-drive.md), [güvenlik tasarımı](guvenlik-tasarimi.md#senkron).

## Neden

Proje sahibi 2026-12-05'te iki şeyi denedi:

- Bir cihazda **Senkronu kapat** dedi; öteki cihaz eşitlemeye devam etti.
- Cihaz listesinde öteki cihazı **Kaldır** ile çıkardı; o cihaz bir sonraki eşitlemede dosyasını yeniden yükledi ve eşitlemeye devam etti.

İkisi de bugünkü tasarıma uygundu: kapatmak yalnızca o cihazın ayarını siler, kaldırmak yalnızca öteki cihazın dosyasını siler. Proje sahibinin beklediği ise öteki cihazın gerçekten durması. İstek (proje sahibinin cevabı "ikisi de"):

1. **Kaldır** öteki cihazı durdursun.
2. **Senkronu kapat** penceresinde "bütün cihazlarda kapat" seçeneği olsun.

## Hedefler

- Kaldırılan cihaz bir sonraki eşitlemesinde senkronunu kendisi kapatır, dosyasını yeniden yüklemez, Windows'ta saklanan Google iznini siler.
- "Bütün cihazlarda kapat" seçilince öteki bütün cihazlar bir sonraki eşitlemelerinde aynı şekilde kapanır.
- Google Drive'da da WebDAV'da da, Android'de de Windows'ta da aynı davranış.
- Durdurulan cihaz neden durduğunu söyler.

## Hedef olmayanlar

- **Gerçek iptal değil.** Kasası hiç açılmayan (eşitleme yapmayan) cihaz notu görmez. Çalınan bir cihazın erişimini kesin kesmenin yolu değişmiyor: Google hesabından KeyKey'in iznini kaldırmak ya da WebDAV'da o cihazın uygulama parolasını iptal etmek. Pencereler bunu söylemeye devam eder.
- Kasa anahtarını değiştirmek, durdurulan cihazdaki kayıtları silmek. Kayıtlar cihazda kalır.
- 1.16 ve öncesini durdurmak: eski sürümler notu tanımaz ve eşitlemeye devam eder.

## Anti-hedefler

- Sunucunun ya da Google'ın sahte bir notla cihazları durdurabilmesi.
- Durdurulan cihazın eşitlenmemiş kayıtlarını kaybetmesi.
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
- **Düz metin** (JSON): `{"v":1,"by":"<notu yazan cihaz>","byName":"<cihaz adı ya da null>","at":<ms>}`. Hedef dosya adındadır, içerikte tekrarlanmaz.

Sunucu ve Google notu okuyamaz, uyduramaz, değiştiremez. Silebilir ya da saklayabilir; o zaman durma gecikir, kasa zarar görmez.

### Taşıyıcılar

Bugün WebDAV ve Drive istemcileri yalnızca `keykey-sync-` önekli dosyaları listeler; Drive istemcisi okuma, yazma ve silmede dosyayı da bu listeden bulur. Bu yüzden notlar görünmezdi: okuma "bulunamadı" der, silme hiçbir şey yapmaz, yazma her seferinde yeni bir kopya açardı. Listeleme `keykey-` önekine genişler (WebDAV'ın klasör listesi, Drive'ın `name contains` sorgusu ve testlerdeki sahte taşıyıcı). Hangi dosyanın ne olduğuna yine `SyncService` kendi ad desenleriyle karar verir; senkron dosyalarının deseni değişmez. [Senkron](senkron.md) ve [Google Drive](google-drive.md) belgelerindeki listeleme tarifi buna göre güncellenir.

### Kaldır

Cihaz listesinde başka bir cihaz için **Kaldır**:

1. `keykey-dur-<cihaz>.keykey` yazılır.
2. `keykey-sync-<cihaz>.keykey` silinir (bugünkü gibi).

Not yazılamazsa (ağ, izin) dosya da silinmez ve hata gösterilir; yarım iş kalmaz. Pencere metni yeni davranışı anlatır: cihaz bir sonraki eşitlemesinde senkronu kapatır; hiç açılmayan bir cihazı kesin durdurmanın yolu (Google izni ya da uygulama parolası) aynen söylenir.

### Bütün cihazlarda kapat

**Senkronu kapat** penceresine "Bütün cihazlarda kapat" kutusu eklenir (varsayılan kapalı). İşaretlenince "dosyayı da sil" kutusu işaretli ve kilitli görünür. Onaylanınca:

1. Ayar silinir (bugünkü gibi; yeni eşitleme başlamaz) ve süren eşitleme beklenir.
2. `keykey-dur-hepsi.keykey` yazılır.
3. Klasördeki **bütün** senkron dosyaları (`keykey-sync-*.keykey`) ve cihaza özel notlar (`keykey-dur-<cihaz>.keykey`) silinir. Notu gören her cihaz zaten hiçbir şey okumadan duracağı için dosyaları okuyacak kimse kalmaz; hiç geri dönmeyen cihazların dosyaları da klasörde artık kalmaz.
4. Windows'ta saklanan Google izni silinir (bugünkü gibi).

Not yazılamazsa senkron bu cihazda yine kapanır, dosyalara dokunulmaz ve ileti öteki cihazlara haber verilemediğini söyler. Bir dosya silinemezse kapanma sürer; ileti bunu söyler.

Kayıtlar her cihazın kendi kasasında kalır. Kapatmadan hemen önce bir cihazda yapılıp henüz yüklenmemiş değişiklikler (ör. kapatan cihazın son 5 saniyedeki düzenlemesi, beklemedeki yükleme iptal edildiği için) öteki cihazlara geçmez; cihazlar arasında fark kalabilir. Pencere bunu kısaca söyler ("Her cihazdaki kayıtlar o cihazda kalır"). Kapatmadan önce son bir eşitleme yapılmaz: kullanıcı durdurmak istiyor ve dosyalar zaten silinecek.

### Eşitlemede not denetimi

Her eşitlemenin başında, listeleme sonrasında ve hiçbir şey indirilmeden:

1. Listede `keykey-dur-<bu cihaz>.keykey` ya da `keykey-dur-hepsi.keykey` varsa okunur ve açılır.
2. Açılamayan not (bozuk, başka kasanın, sürüm baytı bilinmeyen) görmezden gelinir; eşitleme normal sürer. Bu, bilinen sınırlarda yazılır.
3. Geçerli bir not varsa eşitleme hiçbir şey indirmeden, birleştirmeden ve yüklemeden durur. Cihaz sırasıyla:
   1. kendi senkron dosyası varsa siler,
   2. kendisine ait `keykey-dur-<bu cihaz>.keykey` notunu siler (`hepsi` notu öteki cihazlar için kalır),
   3. senkron ayarını siler,
   4. Windows'ta saklanan Google iznini siler,
   5. durma bilgisini kaydeder ve gösterir (aşağıda).

   1. ve 2. adım başarısız olursa yine durur; kalan dosya ya da not, kullanıcı senkronu yeniden açana ya da başka bir cihazdan **Kaldır** ya da "Bütün cihazlarda kapat" denene kadar klasörde kalır (bilinen sınır). Durduktan sonra cihaz klasöre bir daha bağlanmaz; temizlik için izin saklanmaz.

Durdurulan cihazın kayıtlarına dokunulmaz. Durma bilerek "son bir kez birleştir" yapmaz.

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

Bilinen sonuç: "hepsini kapat"tan sonra bir cihaz senkronu yeniden açarsa `hepsi` notu silinir; notu henüz görmemiş (o arada hiç eşitlememiş) bir cihaz kapanmadan eşitlemeye devam eder. Kullanıcı senkronu yeniden açtığı için bu kabul edilir. Saat karşılaştırması bilerek kullanılmaz: cihaz saatleri farklı olabilir.

### Eski notun yeniden konması

Sunucu (ya da Google) eski, gerçek bir notu saklayıp senkron yeniden açıldıktan sonra klasöre geri koyabilir. Not yalnızca kasaya ve dosya adına bağlı olduğu için geçerli sayılır ve cihazlar senkronu kapatır; Windows'ta Google izni yeniden istenir. Kayıtlara, gizliliğe ve bütünlüğe etkisi yoktur: sunucu bugün de dosyaları silerek ya da saklayarak senkronu durdurabiliyor. Bilinen sınır olarak yazılır. Notu bir "senkron kuşağına" bağlamak senkron dosyasının biçimini ve ayarları değiştirmeyi gerektirirdi; bu kazanç için değmez.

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
- **Servis** (sahte taşıyıcıyla): Kaldır not yazar ve dosyayı siler; not yazılamazsa dosya silinmez. "Hepsini kapat" notu yazar, bütün senkron dosyalarını ve cihaz notlarını siler; not yazılamazsa dosyalara dokunmaz. Kendi notu ya da `hepsi` notu olan cihaz hiçbir şey indirmeden, birleştirmeden ve yüklemeden durur, dosyasını ve kendi notunu siler, `hepsi` notunu silmez. Başka kasanın, bozuk, bilinmeyen sürümlü ve başka cihaza ait not durdurmaz. Yeniden açma notları siler; silemezse açma durur.
- **Kontrolcü:** durunca ayar silinir, Google izni unutulur, durma bilgisi cihaz sırrına yazılır ve ileti doğru cihaz adını taşır; silmeler başarısız olsa da durur.
- **Açma yolları:** Senkronu aç, Senkrondan kur ve Katıl notları ayar ya da kasa yazılmadan önce siler; vazgeçilince silmez.
- **Arayüz:** Kaldır ve Senkronu kapat pencerelerinin yeni metinleri ve kutusu; "hepsi" seçilince dosya kutusunun kilitlenmesi; erişilebilirlik (ekran okuyucu etiketleri).
- **Kripto:** notun AD'si ve anahtarı; başka bağlamın anahtarıyla açılmaması.
- **Gerçek cihaz:** telefon ve Windows arasında Drive'la iki senaryo (Kaldır, Bütün cihazlarda kapat), proje sahibiyle.

## Kurucuya bırakılanlar

- Notu okuyup yazan kodun yeri (senkron servisi ya da ayrı küçük bir sınıf); şifreleme cihaz sırlarının şifreleyicisiyle aynı kalıpta.
- Durmanın kontrolcüye nasıl iletileceği (ayrı bir sonuç türü ya da istisna).
- Metinlerin tam ifadesi (yukarıdaki anlamla, kısa).

## Proje sahibine sorulmadan verilen kararlar

Taze bir alt ajanın kurucu okumasından (2026-12-05) çıkan sorular, proje sahibinin "A ile devam et" onayına dayanarak şöyle kararlaştırıldı:

1. **Eski notun yeniden konması** bilinen sınır; notlar bir senkron kuşağına bağlanmaz (biçim ve ayar değişikliği gerekirdi, etkisi yalnızca senkronun kapanması).
2. **Durma bilgisi** ayarlarda değil cihaz sırrında saklanır; ayar ve yedek biçimi değişmez, kilitten sonra da görünür.
3. **Duran cihaz son bir birleştirme yapmaz**; "hepsini kapat" da kapatmadan önce eşitlemez. Fark kalabileceği pencerede söylenir.
4. **"Hepsini kapat" bütün senkron dosyalarını siler** (ilk taslakta her cihaz kendi dosyasını silecekti; notu gören hiçbir cihaz dosya okumadığı için gerekçesi yoktu).
5. **Duran cihaz silmeler başarısız olsa da durur**, temizlik için izin saklamaz; kalanlar bilinen sınır.
6. **Notlar açma onayından sonra, ayar ya da kasa yazılmadan önce silinir**; silinemezse açma durur.
7. **Taşıyıcıların listelemesi `keykey-` önekine genişler.**
