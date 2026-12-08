# Yayın

KeyKey yalnızca Google Play'de dağıtılır. Bu belge anahtarları, sürüm numarasını ve bir sürümün nasıl çıkarıldığını anlatır.

## Anahtarlar

| Anahtar | Nerede | Ne işe yarar |
|---|---|---|
| **Uygulama imza anahtarı** | Google'da (Play App Signing). Bizde kopyası yok. | Kullanıcıların telefonuna giden APK'ları imzalar. Play Console bu anahtarın sertifika özetlerini (SHA-1, SHA-256) "Uygulama bütünlüğü" sayfasında gösterir; uygulamanın imzasına bağlı her şey (site doğrulaması, Google girişi) bu özetleri kullanır. |
| **Yükleme anahtarı** | GitHub'daki `yayin` ortamının gizli değerlerinde; şifreli arşivi D: diskinde ve Google Drive'da. | Play'e gönderilen AAB'yi imzalar. Play yalnızca bu anahtarla imzalı AAB'yi kabul eder. |
| Hata ayıklama anahtarı | Geliştiricinin bilgisayarında (`~/.android/debug.keystore`). | Yerel derlemeler ve emülatör denemeleri. |

### Yükleme anahtarı

[`yukleme-anahtari-olustur.sh`](../scripts/yukleme-anahtari-olustur.sh) anahtarı bir kez üretir:

- RSA 4096 bit, 30 yıl geçerli, takma adı `keykey-upload`.
- Anahtarın kendi parolası rastgele üretilir. Anahtar ve parolası, 7z ile AES-256 şifreli bir arşive girer (dosya adları da gizli). Arşivin parolasını proje sahibi seçer ve kâğıda yazar.
- Arşiv `D:\KeyKey-yukleme-anahtari\` klasörüne (USB bellek E: takılıysa oraya da) yazılır ve kopyaların özeti denetlenir. Proje sahibi arşivi Google Drive'a da yükler.
- Anahtar, `yayin` ortamına dört gizli değer olarak girer: `KEYKEY_UPLOAD_KEYSTORE_BASE64`, `KEYKEY_UPLOAD_KEYSTORE_PASSWORD`, `KEYKEY_UPLOAD_KEY_PASSWORD`, `KEYKEY_UPLOAD_KEY_ALIAS`. Sertifikanın SHA-256 özeti de depo değişkeni olur: `KEYKEY_UPLOAD_CERT_SHA256`. Şifresiz dosyalar silinir.

Betik Git Bash'te, ayrı bir pencerede çalıştırılır: `cd /c/KeyKey && bash resources/scripts/yukleme-anahtari-olustur.sh`. `--deneme` bayrağıyla geçici bir klasöre yazar ve GitHub'a hiçbir şey göndermez.

**Yükleme anahtarı kaybolursa ya da sızarsa:** eski arşivi (`D:\KeyKey-yukleme-anahtari\keykey-yukleme-anahtari.7z`, E:'deki kopyası da) başka bir klasöre taşı; betik var olan bir arşivin üstüne yazmaz. Betiği yeniden çalıştır, yeni anahtarı üretip `yayin` ortamına yükler. Yeni arşivi açıp sertifikayı dışa aktar: `keytool -export -rfc -keystore keykey-yukleme-anahtari.jks -alias keykey-upload -file yukleme-sertifikasi.pem`. Play Console → Test ve yayın → Uygulama bütünlüğü → "Yükleme anahtarını sıfırla" ile `.pem` dosyasını gönder. Google onaylayınca (birkaç gün sürebilir) yeni anahtar geçerli olur. Uygulamanın imzası değişmez: kullanıcılar bir şey fark etmez.

## Sürüm numarası

`pubspec.yaml`'daki `version: <ad>+<derleme numarası>` satırı iki şey belirler:

- **Ad** (`versionName`) [anlamsal sürümdür](https://semver.org/lang/tr/): `BÜYÜK.KÜÇÜK.YAMA`. Kasa veya yedek biçimini eskisiyle açılamayacak şekilde değiştiren sürüm büyük numarayı artırır, yeni özellik küçük numarayı, yalnızca düzeltme yama numarasını.
- **Derleme numarası** (`versionCode`) her yayında 1 artar ve hiç azalmaz. **Play'e bir kez yüklenen numara bir daha kullanılamaz**, yükleme silinse bile. Bu yüzden Play'e yalnızca yayın iş akışının imzaladığı AAB yüklenir; deneme derlemeleri Play'e gitmez.
- Sürüm adında `-` olan etiketler (`v1.14.0-beta.1` gibi) ön sürüm sayılır.
- Değişiklikler [değişiklik günlüğüne](../CHANGELOG.md) "Yayımlanmamış" başlığı altında yazılır; yayında başlık sürümün adını alır.

### "Yenilikler" metinlerinin biçimi

Proje sahibi (2026-12-08), Store'un 1.22.0 metni için: "bu tip yenilik açıklamaları iyi, bütün platformlarda böyle hazırla". Play (`changelogs/<derleme numarası>.txt`), Microsoft Store ([`microsoft-store/`](../microsoft-store/)) ve GitHub yayın notunun baş kısmı aynı biçimde yazılır:

- Her değişiklik bir madde: kısa konu, iki nokta, sonra kullanıcının ne kazandığı ve nasıl kullanacağı (tuş, menü yolu: "Ayarlar → Kilit"). Senli, sıcak dil; teknik terim yok.
- Düzeltme, görünen sonucuyla anlatılır ("Windows Hello artık küçük pencerenin arkasında kalmıyor, her zaman en önde çıkıyor"), "hata düzeltildi" diye değil.
- O platformun aldığı son sürümden bu yana olan her şey (Store 1.17.0'dan 1.21.1'e geçerken aradaki her şey yazıldı).
- "Hata düzeltmeleri ve iyileştirmeler" gibi dolgu satırı yok. Türkçe ve İngilizce aynı maddeler.
- Örnek: `• Yeni kilit seçeneği "Bilgisayar kilitlenince": Windows oturumun açıkken kasa da açık kalır, kısayol hiç sormadan doldurur. Win+L, ekranın kapanması ve uyku kilitler.`

## Sürüm çıkarmak

1. `pubspec.yaml`'daki `version` satırını güncelle ve değişiklik günlüğündeki "Yayımlanmamış" başlığını sürümün adıyla değiştir (`## 1.14.0`). Etiket, bu satırdaki sürümün başına `v` eklenmiş hâli olmalı: `version: 1.14.0+21` için `v1.14.0`. Uyuşmazsa iş akışı durur.
2. Play'in "Bu sürümdeki yenilikler" metnini [yukarıdaki biçimde](#yenilikler-metinlerinin-biçimi) iki dilde yaz: `fastlane/metadata/android/{en-US,tr-TR}/changelogs/<derleme numarası>.txt` (en çok 500 karakter). Yoksa CI'daki `check-fastlane.py` durur.
3. Değişikliği `main`'e birleştir.
4. Etiketi at ve gönder: `git tag v1.14.0 && git push origin v1.14.0`.
5. İş akışını GitHub'da onayla (Actions → çalışma → "Review deployments").
6. Taslak sürümden `keykey-<sürüm>.aab`'yi indir ve Play Console'da önce iç test kanalına yükle. Eşleme dosyasını ayrıca yüklemek gerekmez: AAB içinde (`BUNDLE-METADATA/com.android.tools.build.obfuscation/proguard.map`) taşınır ve Play onu kendisi alır (Android Gradle eklentisi 4.1 ve sonrası; 1.16.0'da denetlendi). Taslaktaki `keykey-<sürüm>-mapping.txt` yedek kopyadır; gerekirse Test ve yayın → App bundle gezgini → sürüm → İndirilenler → Öğeler'den yüklenir. "Yenilikler" metnini `fastlane/metadata/android/<dil>/changelogs/<derleme numarası>.txt`'den kopyala. İç testte sorun yoksa sürümü sonraki kanala (kapalı test, üretim) yükselt.
7. Taslak yalnızca depo sahibine görünür. Taslak, iş akışı bitip dosyalar denetlenince yayımlanır (en son sürüm olarak); Store'u ya da Play'i beklemez. Store 2026-12-07'de bekletilmişti; 1.17.0 onaylanınca (2026-12-08) yeniden güncelleniyor: taslaktaki MSIX Partner Center'a yüklenir (aşağıda "Store'a yükleme"), Store'un "Bu sürümdeki yenilikler" metni [`microsoft-store/`](../microsoft-store/) altındaki açıklama dosyalarında. Taslağa gerekirse kısa bir Android bölümü eklenir; README'deki Windows kurucusu bağlantısı yayınlar sayfasına gider. 1.16.0 bu yolla 2026-12-05'te ilk herkese açık GitHub yayını oldu; daha eski taslaklar (1.13.0, 1.15.0, 1.15.1) aynı gün silindi, etiketleri duruyor.

### Windows (1.15.0'dan)

Aynı etiket Windows dosyalarını da üretir ([`yayin-zinciri.yml`](../../.github/workflows/yayin-zinciri.yml)'deki "Windows paketleri" işi, `windows-2025`): Store'a gidecek imzasız `KeyKey-<sürüm>-windows-x64.msix` ve GitHub'daki `KeyKey-<sürüm>-windows-x64-kurulum.exe`. İkisi de yayın denetiminden ([`check-windows-release.ps1`](../scripts/check-windows-release.ps1): beklenen DLL listesi, MSIX'te yalnızca `runFullTrust`) geçer ve taslağa girer; yayın notunun sonuna Windows bölümü ve SHA-256 özetleri eklenir ([`windows-surum-notu.sh`](../scripts/windows-surum-notu.sh)). Bu iş anahtar kullanmaz, onay beklemez.

- **Gerekenler:** GitHub sırları `GOOGLE_DESKTOP_CLIENT_ID` ve `GOOGLE_DESKTOP_CLIENT_SECRET` (Google Cloud'daki masaüstü istemcisinin JSON'ından), GitHub değişkenleri `KEYKEY_MSIX_IDENTITY_NAME`, `KEYKEY_MSIX_PUBLISHER` ve `KEYKEY_MSIX_PUBLISHER_DISPLAY_NAME` (Partner Center → Ürün kimliği). Biri eksikse gerçek yayın durur; prova deneme kimliğiyle ve Drive'sız derler. Sırlar düz metin olarak girilir: PowerShell'den boru ile verilen metnin başına görünmez U+FEFF (BOM) eklenebilir; 1.15.0'da böyle oldu ve Store sürümü Google'a bağlanamadı. Zincir baştaki ve sondaki BOM'u ve boşluğu atar, biçim yine tutmazsa durur; uygulama da kimliği kırparak kullanır.
- **Store'a yükleme:** taslaktan MSIX'i indir, Partner Center'da yeni gönderimin "Paketler" adımına yükle; Store metinleri ve formlar [`microsoft-store/`](../microsoft-store/) altında. Store paketi kendisi imzalar.
- **Yerelde:** `flutter build windows --release`, sonra `powershell -ExecutionPolicy Bypass -File resources/scripts/windows-paketle.ps1` (Windows SDK ve Inno Setup 6 gerekir). MSIX'i bu bilgisayarda denemek için [`windows-msix-deneme-imza.ps1`](../scripts/windows-msix-deneme-imza.ps1) (UAC onayı ister, iş bitince `-Kaldir`).

### Yayın iş akışı

[`yayin.yml`](../../.github/workflows/yayin.yml), `v*` etiketinde [`yayin-zinciri.yml`](../../.github/workflows/yayin-zinciri.yml)'yi çağırır; zincir yalnızca okuma izniyle çalışır:

1. **Derleme** (anahtara erişmez): etiket `pubspec.yaml` ile uyuşuyor mu, mağaza metinleri Play'in sınırlarında mı; `flutter build appbundle --release`. Maven Central'ın geçici 429 hatasında derleme yeniden denenir ([`yeniden-dene.sh`](../scripts/yeniden-dene.sh)). Çıktı imzasız AAB ve `mapping.txt`.
2. **İmza ve denetim** (`yayin` ortamı, proje sahibinin onayı): anahtar parolalarla açılıyor mu; [`imzala.sh`](../scripts/imzala.sh) AAB'yi `jarsigner` ile imzalar ve doğrular; [`aab-sertifikasi.sh`](../scripts/aab-sertifikasi.sh) sertifika özetini `KEYKEY_UPLOAD_CERT_SHA256` ile karşılaştırır; bundletool AAB'den evrensel bir APK üretir (tek kullanımlık bir anahtarla imzalanır, yükleme anahtarı bundletool'a verilmez) ve [`check-release-apk.sh`](../scripts/check-release-apk.sh) onu denetler (izinler, şifresiz trafiğin ve derin bağlantının kapalı olması, R8, semboller, yayına girmemesi gereken dosyalar, deneme değerleri). Anahtar dosyası işin sonunda, iş düşse de silinir.
3. **Taslak sürüm** (`yayin.yml`'deki tek yazma izinli iş): `keykey-<sürüm>.aab` ve `keykey-<sürüm>-mapping.txt`; notlar değişiklik günlüğünün o sürüme ait bölümü ([`surum-notu.sh`](../scripts/surum-notu.sh)). Taslak yalnızca depoya yazma yetkisi olanlara görünür. Ara dosyalar (artifact) en çok 1 gün, imza onayını bekleyen imzasız AAB 30 gün tutulur.

### Yayın provası

[`yayin-provasi.yml`](../../.github/workflows/yayin-provasi.yml) aynı zinciri tek kullanımlık bir anahtarla çalıştırır: yayın dosyalarına dokunan her PR'da, haftada bir ve elle. Gerçek anahtara erişmez, taslak oluşturmaz. Betik testleri ([`yeniden-dene-test.sh`](../scripts/yeniden-dene-test.sh), [`surum-notu-test.sh`](../scripts/surum-notu-test.sh)) ve değişiklik günlüğünde güncel sürümün bölümü olduğu da burada denetlenir. Etiket bu yüzden ilk kez çalışan bir zinciri tetiklemez.

Flutter sürümü `ci.yml` ve `yayin-zinciri.yml`'de aynı olmalı; CI'daki "Sürüm uyumu" adımı denetler.

## Play'e ilk yükleme ve testler

Play Console'daki adımlar, mağaza metinleri ve formların cevapları [`resources/google-play/`](../google-play/) klasöründe.
