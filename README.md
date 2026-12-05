<div align="center">

<img src="resources/design/keykey-simge-yuvarlak.svg" width="96" alt="KeyKey simgesi">

# KeyKey

**Android ve Windows için hesapsız, sunucusuz, açık kaynak parola yöneticisi ve 2FA doğrulayıcı.**

[![CI](https://github.com/aaudraa/KeyKey/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/aaudraa/KeyKey/actions/workflows/ci.yml)
![Android 11 ve üstü](https://img.shields.io/badge/Android-11%2B-3DDC84?logo=android&logoColor=white)
[![Windows 11](https://img.shields.io/badge/Windows-11-0078D4?logo=windows11&logoColor=white)](https://apps.microsoft.com/detail/9N6RL9152D21)
[![Lisans: GPL-3.0](https://img.shields.io/badge/lisans-GPL--3.0-blue)](LICENSE)

[Kullanım kılavuzu](resources/docs/kullanim.md) · [Güvenlik tasarımı](resources/docs/guvenlik-tasarimi.md) · [Site](https://aaudraa.github.io/KeyKey/) · [Gizlilik](https://aaudraa.github.io/KeyKey/gizlilik/) · [Değişiklik günlüğü](resources/CHANGELOG.md) · [English](#in-english)

<img src="resources/design/kilavuz/04-kasa-listesi.webp" width="190" alt="Kasa listesi">
<img src="resources/design/kilavuz/09-2fa-kodlari.webp" width="190" alt="2FA kodları">
<img src="resources/design/kilavuz/08-parola-uretici.webp" width="190" alt="Parola üretici">
<img src="resources/design/kilavuz/15-koyu-tema.webp" width="190" alt="Koyu tema">

</div>

> [!IMPORTANT]
> KeyKey bağımsız bir güvenlik denetiminden geçmedi. Kodun en kritik bölümleri (şifreleme, kilit, senkron, yedek ve otomatik doldurma) çok ajanlı bir yapay zekâ incelemesinden geçirildi ve bulgular düzeltildi. Şifreli yedeğini düzenli al ve telefonun dışında da sakla.

## Neden KeyKey?

- **Verilerin sende kalır.** KeyKey'in sunucusu ve hesabı yok; her şey telefonunda ve bilgisayarında şifreli olarak durur.
- **Parolaların şifresiz hiçbir yere gitmez.** İnternete yalnızca senin açtığın özellikler çıkar: sızıntı kontrolüne parola özetinin ilk 5 karakteri gider; isteğe bağlı senkron, kasanı kendi Google Drive'ın ya da kendi WebDAV sunucun (Nextcloud, ownCloud…) üzerinden ana parolanla uçtan uca şifreli eşitler; isteğe bağlı site doğrulaması, otomatik doldurmada uygulamanın sitesinin `assetlinks.json` dosyasını okur. Ağ kodu beş dosyada durur (sızıntı kontrolü, WebDAV, Google Drive, Windows'ta Google girişi, site doğrulaması); dışına çıkmadığı her derlemede otomatik olarak denetlenir.
- **Yedeğin senin kontrolünde.** Şifreli yedeği istediğin klasöre elle ya da otomatik olarak alırsın.
- **Kodu açık.** Uygulamanın ne yaptığını herkes inceleyebilir.

## Özellikler

| Alan | Özellikler |
|---|---|
| **Ana sayfa ve kasa** | Kasa sağlığı, son kullanılanlar ve 2FA kodları tek bakışta; parolalar, kartlar ve notlar tek Kasa sekmesinde bölüm bölüm; renkli kayıtlar ve uygulama simgeleri |
| **Parola kasası** | Arama, klasörler, favoriler, toplu seçim, çöp kutusu, parola geçmişi; parola üretici ve güç ölçer; zayıf ve tekrar eden parolaları gösteren parola raporu; isteğe bağlı sızıntı kontrolü (Have I Been Pwned) |
| **Kartlar ve notlar** | Banka kartları (numara, son kullanma, güvenlik kodu, PIN; marka numaradan anlaşılır) ve güvenli notlar |
| **2FA doğrulama** | TOTP, HOTP ve Steam Guard kodları; QR ile ekleme; Google Authenticator, Aegis ve 2FAS'tan aktarım; kodları göstermek için isteğe bağlı ek onay |
| **Otomatik doldurma** | Android uygulamalarında ve tarayıcılarda parola doldurma ve kaydetme, ödeme formlarında kart doldurma; uygulamalar imza sertifikasıyla eşleşir, şüpheli durumlarda uyarı verilir |
| **Passkey** | Android 14 ve üstünde passkey sağlayıcısı: sitelerde ve uygulamalarda passkey oluşturma ve onunla giriş; passkey'ler kasada şifreli, yedek ve senkronla taşınır; Bitwarden ve KeePassXC'den içe aktarma |
| **Kilit** | Ana parola, parmak iziyle ya da Windows Hello ile açma, kurtarma anahtarı; otomatik kilitlenme ve arka planda kilitlenme süresi |
| **Yedekleme** | Şifreli yedek, otomatik yedek ve geri yükleme; Bitwarden, Chrome, Firefox ve KeePassXC'den içe aktarma, KeePass dosyalarını (`.kdbx`) doğrudan açma; başka bir parola yöneticisine geçmek için şifresiz dışa aktarma (CSV ya da JSON) |
| **Senkron** | Kendi Google Drive'ın ya da kendi WebDAV sunucun üzerinden telefonlar ve bilgisayarlar arasında uçtan uca şifreli eşitleme; yeni cihazı senkrondan kurma, başka kasası olan cihazı katma |
| **Windows** | Aynı kasa bilgisayarda: Windows'un kendi görünümünde menü, liste ve ayrıntı yan yana; Windows Hello, pano geçmişine girmeyen kopyalama, ekran görüntüsü engeli, klavye kısayolları, panodan QR okuma (otomatik doldurma yok) |
| **Görünüm** | Yüzen cam menü, açık, koyu ya da sistem teması; Türkçe ve İngilizce |

## Kurulum

KeyKey Android 11 ve üstünde çalışır ve Google Play'den kurulur. Play'deki bağlantı, uygulama yayına girince burada olacak.

**Windows 11 (1.15.0'dan):** [Microsoft Store'dan](https://apps.microsoft.com/detail/9N6RL9152D21) (önerilen, kendiliğinden güncellenir) ya da [yayınlar](https://github.com/aaudraa/KeyKey/releases) sayfasındaki `KeyKey-<sürüm>-windows-x64-kurulum.exe` ile. Kurucu imzasız olduğu için Windows SmartScreen uyarır: **Ek bilgi** → **Yine de çalıştır**; önce dosyayı yayın notundaki SHA-256 özetiyle karşılaştır (`Get-FileHash`). Ayrıntılar [kılavuzun Windows bölümünde](resources/docs/kullanim.md#windows).

<img src="resources/microsoft-store/ekran-goruntuleri/01-kasa-tr.png" width="760" alt="Windows'ta KeyKey: solda menü, ortada kasa, sağda seçilen kaydın ayrıntısı">

İlk kasa, otomatik doldurma, 2FA, yedekleme ve bilinen sınırlar ekran görüntüleriyle [kullanım kılavuzunda](resources/docs/kullanim.md).

## Güvenlik yaklaşımı

- Kasanın şifrelemesi için kendi kriptografimizi yazmıyoruz; denenmiş [libsodium](https://libsodium.org) kütüphanesini kullanıyoruz.
- Ana parolandan anahtar türetmek için **Argon2id**, verileri şifrelemek için **XChaCha20-Poly1305** kullanılıyor.
- 2FA kodları (TOTP, HOTP) ve başka uygulamaların şifreli dışa aktarmalarını açmak için gereken birkaç standart algoritmayı biz uyguluyoruz; hepsi RFC test vektörleriyle doğrulanıyor.
- Ana parola hiçbir yerde saklanmaz. Onu ve kurtarma anahtarını birlikte kaybedersen verilerin geri getirilemez; bunu yapabilecek bir sunucu ya da arka kapı yok. Senkron sunucusu da yalnızca şifreli dosya görür.
- KeyKey hiçbir veri toplamaz ([gizlilik bildirimi](https://aaudraa.github.io/KeyKey/gizlilik/)).

Neyin korunduğu ve neyin korunmadığı [güvenlik tasarımı belgesinin](resources/docs/guvenlik-tasarimi.md) "Tehdit modeli" ve "Bilinen sınırlar" bölümlerinde. Projenin OWASP MASVS'e göre yaptığı kendi denetimi [denetim belgesinde](resources/docs/guvenlik-denetimi.md).

Bir güvenlik açığı bulursan lütfen [güvenlik politikasındaki](.github/SECURITY.md) adımları izle, herkese açık issue açma.

## Proje hakkında

KeyKey'in kodunun büyük kısmı bir yapay zekâ kodlama asistanıyla yazıldı; yönü ve kararları proje sahibi belirledi, uygulamayı kendi telefonunda kullanarak denedi. Bu yüzden testlere, belgelenmiş kararlara ve dışarıdan incelemeye ayrıca önem veriliyor:

- 2900'ü aşkın Dart birim testi ve Kotlin testleri her değişiklikte CI'da koşuyor; emülatör testleri her fazın sonunda çalıştırılıyor.
- CI her değişiklikte gizli bilgi taraması ve APK güvenlik denetimi yapıyor; yayın zinciri her hafta ve yayın dosyalarına dokunan her değişiklikte tek kullanımlık bir anahtarla baştan sona deneniyor.
- Her kararın gerekçesi [yol haritasında](resources/yol-haritasi.md) yazılı. İnceleme ve geri bildirim için [issue'lar](https://github.com/aaudraa/KeyKey/issues) açık.

| Belge | İçerik |
|---|---|
| [Kullanım kılavuzu](resources/docs/kullanim.md) | Kurulumdan yedeklemeye adım adım, ekran görüntüleriyle |
| [Güvenlik tasarımı](resources/docs/guvenlik-tasarimi.md) | Tehdit modeli, anahtar hiyerarşisi, bilinen sınırlar |
| [Güvenlik denetimi](resources/docs/guvenlik-denetimi.md) | OWASP MASVS'e göre kendi denetimimiz |
| [Senkron](resources/docs/senkron.md) | Senkronun tasarımı: dosyalar, birleştirme, çakışmalar |
| [Yayın](resources/docs/yayin.md) | Anahtarlar, sürüm numarası, Google Play'e yükleme |
| [Bağımlılıklar](resources/docs/bagimliliklar.md) | Kullanılan paketler, lisanslar, derlemede indirilenler |
| [Değişiklik günlüğü](resources/CHANGELOG.md) | Sürümlerde ne değişti |
| [Yol haritası](resources/yol-haritasi.md) | Fazlar, kararlar, sıradaki işler |

## Geliştirme

[Flutter](https://flutter.dev) ve Dart; Android'e özgü bölümler için Kotlin, Windows'a özgü bölümler için C++. Kasa, kaynaktan derlenen SQLite üstünde kayıt kayıt şifreli tutulur. Proje fazlar hâlinde ilerliyor ve her fazın kendi dalı var; çalışma düzeni [yol haritasında](resources/yol-haritasi.md#çalışma-düzeni), katkı kuralları [katkı rehberinde](.github/CONTRIBUTING.md).

<details>
<summary><b>Windows'ta kurulum</b></summary>

1. [Flutter](https://docs.flutter.dev/get-started) ve Android Studio'yu kur.
2. [Git for Windows](https://git-scm.com/install/windows) kurup `C:\Program Files\Git\bin` klasörünü PATH'e ekle.
3. GNU Make kur: `winget install ezwinports.make`
4. Visual Studio'yu "Desktop development with C++" iş yüküyle kur.
5. Düzenleyiciyi yeniden başlat, sonra çalıştır:

```powershell
flutter pub get
flutter test
flutter run

# Emülatör testleri, çalışan bir emülatör gerekir
flutter test integration_test -d <emülatör>

# Parmak izi, pano ve kamera betikleri dahil bütün cihaz testleri
bash resources/scripts/all-device-tests.sh <emülatör>
```

Repoyu `C:\KeyKey` gibi kısa bir yola klonla. Uzun yollarda libsodium derlemesi hata verebiliyor. Ayrıntılar yol haritasının [Geliştirme ortamı](resources/yol-haritasi.md#geliştirme-ortamı) bölümünde.

</details>

## In English

KeyKey is an open-source password manager and 2FA authenticator for Android 11+ and, from 1.15.0, Windows 11, with no account and no server. The vault stays encrypted on your device (libsodium: Argon2id and XChaCha20-Poly1305). Optional end-to-end encrypted sync goes through your own Google Drive or your own WebDAV server (Nextcloud, ownCloud…). The app is available in English and Turkish; the project's documents are in Turkish. KeyKey is distributed on Google Play; the Windows version on the [Microsoft Store](https://apps.microsoft.com/detail/9N6RL9152D21) and as an unsigned installer in GitHub releases (check its SHA-256 against the release notes; SmartScreen: "More info" → "Run anyway").

- A home screen with vault health, recent items and 2FA codes; password vault, bank cards and secure notes in one Vault tab, TOTP/HOTP/Steam codes, autofill for apps and browsers, a passkey provider (Android 14+), encrypted and automatic backups, imports from Bitwarden, Chrome, Firefox, KeePassXC, KeePass (.kdbx) files, Google Authenticator, Aegis and 2FAS.
- Most of the code was written with an AI coding assistant; the owner set the direction and tested it on their own phone. It has not had an independent security audit. Its most critical parts (crypto, lock, sync, backup, autofill) went through a multi-agent AI review, and the findings were fixed.
- English documents: [security design summary](resources/docs/security-summary.md), [privacy policy](https://aaudraa.github.io/KeyKey/privacy/), [terms of use](https://aaudraa.github.io/KeyKey/terms/) and [security policy](.github/SECURITY.md#security-policy).

## Lisans

© 2026 KeyKey geliştiricileri. KeyKey, [GNU GPL v3.0](LICENSE) lisansıyla dağıtılır: kaynak kodunu inceleyebilir, değiştirebilir ve aynı lisansla paylaşabilirsin. Google Drive senkronu için Google Play hizmetleri kütüphaneleriyle birlikte dağıtılabilmesine [ek izin](resources/LISANS-EK-IZNI.md) verilmiştir (GPL-3.0 madde 7). KeyKey **hiçbir garanti olmadan**, olduğu gibi sunulur (lisansın 15. ve 16. maddeleri). Uygulamayı ilk açtığında [kullanım koşulları](https://aaudraa.github.io/KeyKey/kosullar/) ([English](https://aaudraa.github.io/KeyKey/terms/)) gösterilir. Kullanılan kütüphanelerin lisansları uygulamada Ayarlar → Hakkında → Lisanslar'da ve [bağımlılıklar belgesinde](resources/docs/bagimliliklar.md).
