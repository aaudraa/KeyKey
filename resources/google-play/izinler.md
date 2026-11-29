# İzinler ve hassas API'ler

Play incelemesinde bir izin ya da hassas API için gerekçe istenirse cevaplar burada. Uygulamanın istediği izinlerin tam listesi CI'da yayın APK'sından okunur ve [`check-release-apk.sh`](../scripts/check-release-apk.sh) beklenen listeyle karşılaştırır; listeye yeni bir izin girerse bu belge de güncellenir.

## İzinler

| İzin | Ne zaman | Gerekçe (Play'e İngilizce) |
|---|---|---|
| `CAMERA` | Yalnızca 2FA QR kodu tararken, çalışma anında istenir | Scans two-factor authentication QR codes. Frames are decoded on the device and never stored or sent. |
| `USE_BIOMETRIC`, `USE_FINGERPRINT` | Kullanıcı parmak iziyle açmayı açarsa | Unlocks the vault with a fingerprint. The key is bound to strong biometrics in Android Keystore. |
| `INTERNET` | Kullanıcının açtığı üç özellik | Optional breach check (k-anonymity), optional end-to-end encrypted sync to the user's own WebDAV server, optional verification of an app's website (`assetlinks.json`). |
| `HIDE_OVERLAY_WINDOWS` | Her zaman, Android 12 ve üstünde | Hides other apps' overlay windows while KeyKey is on screen, to prevent tapjacking. |

Kamera izni Flutter'ın `camera` paketinden gelir. Konum, rehber, SMS, arama kaydı, depolama ve bütün dosyalara erişim izinleri istenmez; Play Console'da izin beyan formu gerektiren hiçbir izin yoktur.

## Paket görünürlüğü

`QUERY_ALL_PACKAGES` istenmez. Play bu izni parola yöneticilerine vermiyor. Manifest'teki `<queries>` yalnızca ana ekranda simgesi olan uygulamaları (`MAIN`/`LAUNCHER`) ve güvenilen tarayıcıları adıyla ister. Bunlar otomatik doldurmanın kaydetme ekranında uygulamanın adını ve imza sertifikasını okumak için gerekir. Bu biçim için beyan formu gerekmez.

## Hassas API'ler

| API | Ne yapar | Not |
|---|---|---|
| Otomatik doldurma hizmeti (`BIND_AUTOFILL_SERVICE`) | Uygulamalarda ve tarayıcılarda giriş ve kart doldurur, kaydetme önerir | Kullanıcı Android ayarlarından KeyKey'i doldurma hizmeti seçer. Kasadaki veri yalnızca kullanıcı bir öneriye dokunup kasayı açınca doldurulur. Erişilebilirlik API'si kullanılmaz. |
| Credential Manager sağlayıcısı (`BIND_CREDENTIAL_PROVIDER_SERVICE`) | Android 14 ve üstünde passkey oluşturur ve onunla giriş yapar | Kullanıcı Android ayarlarından KeyKey'i sağlayıcı seçer. |
| `FLAG_SECURE` | Ekran görüntüsünü ve kaydını engeller | Play'in ön yükleme raporundaki ekran görüntüleri bu yüzden siyah çıkar; bu bir hata değildir. |

Erişilebilirlik hizmeti, ön plan hizmeti, tam ekran bildirim ve tam zamanlı alarm kullanılmaz.
