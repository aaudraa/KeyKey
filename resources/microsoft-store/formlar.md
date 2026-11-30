# Partner Center formları

Store'a ilk gönderimde doldurulanlar. Play'deki karşılıkları [`google-play/`](../google-play/) altında; cevaplar aynı gerçeklere dayanır.

## Ürün kurulumu

| Alan | Değer |
|---|---|
| Ürün adı | KeyKey (alınmışsa yeni ad proje sahibiyle seçilir) |
| Kategori | Güvenlik; uymazsa Yardımcı programlar ve araçlar |
| Fiyat | Ücretsiz; uygulama içi satın alma ve reklam yok |
| Pazarlar | Bütün pazarlar |
| Görünürlük | Herkese açık, Store'da aranabilir |
| Cihaz ailesi | Yalnızca masaüstü; paketin `MinVersion`'ı 10.0.22000.0, yani Windows 11 |
| Gizlilik politikası | `https://aaudraa.github.io/KeyKey/privacy/` (Türkçe: `/gizlilik/`) |
| Web sitesi | `https://aaudraa.github.io/KeyKey/` |
| Destek | `https://github.com/aaudraa/KeyKey/issues` |

## Paket

- Taslak GitHub yayınındaki `KeyKey-<sürüm>-windows-x64.msix` ([yayın](../docs/yayin.md)). Paket imzasızdır; Store imzalar.
- Kimlik adı, yayıncı ve yayıncının görünen adı Partner Center → Ürün yönetimi → **Ürün kimliği**'nden alınıp GitHub değişkenlerine girilir: `KEYKEY_MSIX_IDENTITY_NAME`, `KEYKEY_MSIX_PUBLISHER`, `KEYKEY_MSIX_PUBLISHER_DISPLAY_NAME`. Gizli değildir.
- **`runFullTrust` gerekçesi** (kısıtlı yetki için Store sorar): "KeyKey is a Win32 desktop app built with Flutter. Full trust is needed for Windows Hello, clipboard and window-capture protection APIs, and for writing backups to a folder the user chooses. No other restricted capability is used."

## Yaş derecelendirmesi (IARC anketi)

| Soru | Cevap | Neden |
|---|---|---|
| Uygulama türü | Uygulama (oyun değil), yardımcı program / güvenlik | |
| Şiddet, cinsellik, kaba dil, uyuşturucu, kumar | Hayır | Böyle içerik yok |
| Kullanıcılar birbiriyle iletişim kurabiliyor ya da içerik paylaşabiliyor mu | Hayır | Kullanıcılar arası iletişim yok; senkron yalnızca kişinin kendi cihazları arasında |
| Kullanıcının konumunu paylaşıyor mu | Hayır | |
| Dijital satın alma | Hayır | |
| Sınırsız internet erişimi (tarayıcı gibi) | Hayır | Bağlantılar varsayılan tarayıcıda açılır; KeyKey web sayfası göstermez |

Beklenen derece: herkes için (IARC 3+, PEGI 3).

## Ürün beyanları

| Beyan | Cevap |
|---|---|
| Kişisel bilgilere erişir, toplar ya da iletir | Evet: kullanıcının açtığı senkronda şifreli kasa kullanıcının Google Drive'ına ya da kendi sunucusuna gider; Google girişinde hesabın e-postası okunur. Gizlilik politikası adresi yukarıda. |
| Erişilebilirlik yönergelerine göre test edildi | Evet: ekran okuyucu etiketleri, dokunma hedefi ve kontrast testleri, klavyeyle gezinme ([test düzeni](../yol-haritasi.md#test-düzeni)) |
| Başka sürücüye kurulabilir | Evet |

## Ekran görüntüleri

`ekran-goruntuleri/` altında, geniş pencere düzeninde (en az 1366 × 768, PNG), Türkçe ve İngilizce, örnek adlar "furkan" ve "keykey". KeyKey penceresi ekran yakalamasında siyah çıktığı için (`WDA_EXCLUDEFROMCAPTURE`) görüntüler, ekran koruması bir deneme derlemesinde kapatılarak, proje sahibi bilgisayar başındayken çekilir (Faz 3, Görev 13).
