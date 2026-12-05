# Faz 2: Google Drive senkronu, uygulama planı

> **Uygulayan için:** Görevler sırayla, her biri kendi test döngüsüyle yürür (superpowers:executing-plans). Adımlar `- [ ]` ile işaretlenir. Takip: #8.

**Amaç:** Senkronun ikinci taşıyıcısı olarak Google Drive'ın uygulama klasörü; kullanıcı yalnızca Google hesabını seçer.

**Mimari:** Kotlin'de Android'in hesap seçicisi ve `AuthorizationClient`'ı bir pigeon köprüsüyle Dart'a açılır; erişim izni yalnızca bellekte durur. `DriveClient`, mevcut `SyncTransport` arayüzünü Drive REST v3 ile uygular. Birleştirme, dosya biçimi ve akışlar değişmez; ayar kaydındaki senkron bilgisi iki türlü (WebDAV, Drive) olur.

**Teknoloji:** Flutter 3.47.9, Dart 3.13.7, Kotlin, pigeon, `dart:io` `HttpClient`, `com.google.android.gms:play-services-auth`.

**Tasarım:** [`resources/docs/google-drive.md`](../docs/google-drive.md) (temeli [`senkron.md`](../docs/senkron.md)). Plan tasarımdan yola çıkar; ikisi birlikte okunur.

## Genel kurallar

- Uygulama sürümü `1.14.0`; ayar kaydı sürüm `9`; yedek içerik sürümü `7`; senkron dosyası içerik sürümü `6` kalır.
- Tek kapsam: `https://www.googleapis.com/auth/drive.appdata`. Adresler: `https://www.googleapis.com/drive/v3/`, `https://www.googleapis.com/upload/drive/v3/`; testte yalnızca `loopbackHosts`.
- Ağ kodu yalnızca `lib/core/network/` altındaki dört dosyada; `drive_client.dart` `network_audit_test.dart`'ın izin listesine girer.
- Erişim izni, e-posta ve Drive dosya kimlikleri günlüğe, hata mesajına, `toString`'e girmez.
- Etkileşimli yetkilendirme yalnızca kullanıcının dokunduğu düğmeden; otomatik eşitleme hiçbir zaman ekran açmaz.
- Bütün yeni metinler Türkçe ve İngilizce (`lib/l10n/`); commit, yorum ve belgeler Türkçe, kod adları İngilizce; commit biçimi `<tür>(<alan>): <açıklama>`, sonunda `Refs #8`.
- Her görevin sonunda: `dart format --output=none --set-exit-if-changed lib test integration_test`, `flutter analyze`, `flutter test` temiz; gitleaks `git --pre-commit --staged`.

## İnceleme odağı

Tasarımın ima ettiği, en çok can yakacak beş durum; her birinin testi sahibi olan göreve eklendi:

1. **Çok hesaplı telefonda izin başka hesaba ait** → hiçbir dosya isteği yapılmadan `accountMismatch` (Görev 4).
2. **Kullanıcı izni Google hesabından kaldırmış, otomatik eşitleme çalışıyor** → ekran açılmaz, durum "Yeniden bağlan" gösterir; düğmeye basınca izin ekranı açılır ve eşitleme sürer (Görev 5, 6).
3. **Yükleme yarıda kopuyor** (oturum açıldı, `PUT` bağlantı hatası) → `offline`; Drive'daki eski dosya bozulmaz; sonraki eşitleme baştan yükler (Görev 4).
4. **Uygulama klasöründe aynı adda iki dosya** → okumada en son değişen; bu telefon yazarken kendi fazlalarını siler, başkasınınkine dokunmaz (Görev 4).
5. **"Hemen kilitle" ayarında Google ekranı açıkken arka plan** → kasa en çok 3 dakika açık kalır; süre dolarsa kilitlenir ve akış hata göstermeden biter (Görev 6). Google Play hizmetleri yoksa Drive seçeneği kapalı, WebDAV çalışır (Görev 3, 6).

---

### Görev 0: Doğrulama denemesi (atılacak kod)

Tasarımın "Doğrulanacaklar" bölümündeki beş soru. Kod depoya girmez; yalnızca sonuçlar tasarım belgesine işlenir.

**Önkoşul (proje sahibi):** Medium_Phone_API_37.0 emülatörü pencereli açılır, proje sahibi Ayarlar → Google'dan bir Google hesabıyla giriş yapar (deneme hesabı önerilir). Emülatör testleri o sırada çalışmıyor olmalı (makinede tek emülatör kuralı). Emülatör `-no-snapshot` ile açılır; anlık görüntüden açılan emülatör kapanınca hesap girişi silinir.

- [x] **Adım 1:** (Yapıldı 2026-11-29; düğme yerine `am start` ile açılan ayrı bir deneme etkinliği.) Geçici bir dalda (`deneme/drive`, push edilmez) `MainActivity`'ye hata ayıklama düğmesiyle tetiklenen bir Kotlin denemesi: hesap seçici → `AuthorizationRequest` (`setAccount`) → izin; ikinci çağrının etkileşimsiz izin döndürdüğü; Drive'a bir dosya yazma, `about?fields=user(emailAddress)`, dosyanın sürümlerini listeleme ve silme. Ana etkinliğin yaşam döngüsü durumları logcat'e yazılır.
- [x] **Adım 2:** Masaüstü istemcisiyle (`D:\KeyKey-Desktop-Json\*.json`, depoya girmez) scratchpad'de küçük bir Python betiği: tarayıcıyla geri dönüş adresli (loopback) giriş, `drive.appdata`, uygulama klasörünü listeleme. Android'in yazdığı dosya görünüyor mu?
- [x] **Adım 3:** Sonuçları `resources/docs/google-drive.md`'ye işle: "Doğrulanacaklar" bölümü "Doğrulandı" olur, tutmayan noktada tasarım düzeltilir (özellikle kilit istisnası ve Faz 3). Faz 3 sorusu olumsuzsa dur, proje sahibine bildir.
- [x] **Adım 4:** Deneme dalını sil, `git status` temiz. Commit: `belge(drive): doğrulama denemesinin sonuçları`.

### Görev 1: Yedek ve senkron dosyası için ayrı içerik sürümü

**Dosyalar:**
- Değiştir: `lib/core/backup/backup_codec.dart` (`payloadVersion` ve kullanıldığı yerler)
- Test: `test/core/backup/backup_codec_test.dart`, `test/core/backup/backup_format_test.dart`, `test/features/sync/sync_merger_test.dart`

**Arayüzler:**
- Üretir: `BackupCodec.backupPayloadVersion = 7`, `BackupCodec.syncPayloadVersion = 6`; okumada kabul edilen en yüksek sürüm `backupPayloadVersion`.

- [x] **Adım 1: Başarısız testler.** `sync` nesnesiz kodlanan içerik `version: 7`, `sync` nesneli kodlanan içerik `version: 6` taşır; `version: 8` "daha yeni" (`NewerBackupException`); sürüm 6 ve 7 yedek okunur; sürüm 6 senkron dosyası okunur. Kayıt içerik sürümlerini sabitleyen test ayar kaydı `9` ile yedek `7`'yi birlikte sabitler.
- [x] **Adım 2:** `flutter test test/core/backup` → yeni testler FAIL.
- [x] **Adım 3:** `payloadVersion`'ı iki sabite ayır; yazarken `sync` varsa `syncPayloadVersion`, yoksa `backupPayloadVersion`. Belge yorumuna sürüm 7'nin nedenini ekle (ayar kaydı sürüm 9).
- [x] **Adım 4:** `flutter test` → PASS.
- [x] **Adım 5:** Commit `özellik(yedek): yedek içerik sürümü 7, senkron dosyası 6'da kalır`.

### Görev 2: İki türlü senkron bilgisi, ayar kaydı sürüm 9

**Dosyalar:**
- Değiştir: `lib/features/settings/data/app_settings.dart` (`SyncSettings`, `AppSettings.currentVersion`), `lib/app/bootstrap.dart:115-119`, `lib/features/sync/presentation/sync_setup_form.dart:87-91`
- Test: `test/features/settings/app_settings_test.dart`

**Arayüzler:**
- Üretir:
  ```dart
  sealed class SyncSettings {
    DateTime? get lastSyncAt; String? get lastDigest;
    SyncSettings withLastSync(DateTime at, String digest);
    Map<String, Object?> toJson();
    static SyncSettings? tryParse(Object? value);
  }
  final class WebDavSyncSettings extends SyncSettings { Uri folder; String username; String appPassword; ... }
  final class DriveSyncSettings extends SyncSettings { String account; ... }   // account: küçük harf, kırpılmış
  ```
- JSON: WebDAV `{"kind":"webdav","folder","username","appPassword","lastSyncAt","lastDigest"}`; Drive `{"kind":"drive","account","lastSyncAt","lastDigest"}`. `kind` alanı olmayan beş alanlı nesne WebDAV okunur (ayar kaydı 7-8).
- `toString()`: WebDAV `SyncSettings(webdav, <host>)`, Drive `SyncSettings(drive)`; e-posta yok.

- [x] **Adım 1: Başarısız testler.** İki türün gidiş-dönüşü; `kind`'sız eski nesne `WebDavSyncSettings`; bilinmeyen `kind`, fazla ya da eksik alan, boş ya da `@` içermeyen ya da 254'ten uzun `account` → `null`; `account` " Furkan@Gmail.com " → "furkan@gmail.com"; `toString` e-posta ve parola içermez; `AppSettings.currentVersion == 9`.
- [x] **Adım 2:** `flutter test test/features/settings/app_settings_test.dart` → FAIL.
- [x] **Adım 3:** Sınıfları yaz; bugünkü `SyncSettings(...)` çağrılarını `WebDavSyncSettings(...)` yap; `bootstrap.dart`'taki fabrikada `switch` (Drive kolu Görev 5'e kadar `UnimplementedError`). `restore_service.dart`'taki `_sameSync` `toJson` karşılaştırmasıyla olduğu gibi çalışır.
- [x] **Adım 4:** `flutter test` → PASS.
- [x] **Adım 5:** Commit `özellik(senkron): senkron bilgisi WebDAV ya da Drive, ayar kaydı sürüm 9`.

### Görev 3: Google yetkilendirme köprüsü

> Yapıldı (16332b2). Emülatör adımı Görev 7'de gerçek arayüz yolundan yapıldı. Sürüm APK denetimi Play hizmetlerinin iki etkinliğine takıldı; denetim KeyKey'in etkinliklerine daraltıldı ve aynı satırdaki eski bir desen hatası düzeltildi (7fdb8b2).

**Dosyalar:**
- Değiştir: `pigeons/platform_api.dart`, `android/app/build.gradle.kts` (bağımlılık), `android/app/src/main/kotlin/io/github/aaudraa/keykey/MainActivity.kt` (`DriveAuthApi.setUp`), `resources/scripts/check-release-apk.sh` (gerekirse), `resources/docs/bagimliliklar.md`
- Oluştur: `android/app/src/main/kotlin/io/github/aaudraa/keykey/DriveAuth.kt`, `lib/core/platform/drive_auth.dart`
- Üret: `lib/core/platform/platform_api.g.dart`, `PlatformApi.g.kt` (`dart run pigeon --input pigeons/platform_api.dart`)
- Test: `test/core/platform/drive_auth_test.dart`

**Arayüzler:**
- Pigeon:
  ```dart
  enum DriveAuthStatus { ok, consentRequired, cancelled, unavailable, failed }
  class DriveAuthResult { DriveAuthStatus status; String? token; }
  @HostApi() abstract class DriveAuthApi {
    bool isAvailable();
    @async String? chooseAccount();                       // null: vazgeçildi ya da açılamadı
    @async DriveAuthResult authorize(String account, bool interactive);
    @async void clearToken(String token);
  }
  ```
- Dart (`drive_auth.dart`):
  ```dart
  sealed class DriveAuthorization {}   // DriveAuthorized(String token), DriveConsentRequired, DriveAuthCancelled, DriveAuthUnavailable, DriveAuthFailed
  abstract interface class DriveAuth {
    Future<bool> isAvailable();
    Future<String?> chooseAccount();
    Future<DriveAuthorization> authorize(String account, {required bool interactive});
    Future<void> clearToken(String token);
  }
  final class PigeonDriveAuth implements DriveAuth {}
  final driveAuthProvider = Provider<DriveAuth>((ref) => throw UnimplementedError());
  ```
- Kotlin: `isAvailable` = `GoogleApiAvailability.isGooglePlayServicesAvailable == SUCCESS`. `chooseAccount` = `AccountManager.newChooseAccountIntent(null, null, arrayOf("com.google"), null, null, null, null)` ile `awaitActivityResult` (`ActivityResults.kt`), sonuç `KEY_ACCOUNT_NAME`. `authorize` = `Identity.getAuthorizationClient(activity).authorize(AuthorizationRequest` kapsam + `setAccount(Account(account, "com.google"))`); çözüm gerekiyorsa ve `interactive` ise `StartIntentSenderForResult` ile `awaitActivityResult`, sonra `getAuthorizationResultFromIntent`. İstisna metni Dart'a geçmez, yalnızca durum. Bağımlılık sürümü yazıldığı gün Maven'daki son kararlı `play-services-auth`.

- [x] **Adım 1: Başarısız test.** `PigeonDriveAuth`, sahte `DriveAuthApi` ile her `DriveAuthStatus`'u doğru `DriveAuthorization`'a eşler; `ok` ama `token` boşsa `DriveAuthFailed`; `toString`'ler izin içermez.
- [x] **Adım 2:** `flutter test test/core/platform/drive_auth_test.dart` → FAIL.
- [x] **Adım 3:** Pigeon tanımı, üretim, Kotlin sınıfı, Dart sarmalayıcı, `bootstrap.dart`'ta `driveAuthProvider.overrideWithValue(PigeonDriveAuth())`.
- [x] **Adım 4:** `flutter test` → PASS; `flutter build apk --debug` başarılı; `resources/scripts/check-release-apk.sh` yeni izin ya da yerel kütüphane bildirirse gerekçesiyle izin listesine ekle.
- [x] **Adım 5:** Emülatörde (Görev 0'daki hesapla) hata ayıklama derlemesinden bir kez: hesap seç → izin → ikinci çağrı ekransız `ok`. Logcat'te izin ya da e-posta yok (`resources/scripts/logcat-scan.sh`). (Ertelendi: aynı Kotlin çağrıları Görev 0'da denendi; köprü, arayüz gelince Görev 6'nın emülatör adımında gerçek yoldan denenir.)
- [x] **Adım 6:** Commit `özellik(android): Google Drive yetkilendirme köprüsü`.

### Görev 4: Drive istemcisi

> Yapıldı (7164517). Üç yeni hata türünün metinleri derleme kırılmasın diye burada eklendi.

**Dosyalar:**
- Oluştur: `lib/core/network/drive_client.dart`, `test/core/network/drive_client_test.dart`, `test/core/network/fake_drive_server.dart` (yerel `HttpServer`, Drive'ın JSON yanıtlarıyla; `integration_test` da kullanır)
- Değiştir: `lib/core/network/sync_transport.dart` (`SyncFailureKind`'a `consentRequired`, `accountMismatch`, `googleUnavailable`), `test/core/network/network_audit_test.dart` (`_allowed` + yorum "dört dosya")

**Arayüzler:**
- Tüketir: `SyncTransport`, `RemoteFile`, `SyncTransportException`, `isSecureServiceUrl`, `BackupCodec.maxFileSize`, `crypto` (`md5`).
- Üretir:
  ```dart
  typedef DriveTokenSource = Future<String> Function({required bool renew});
  final class DriveClient implements SyncTransport {
    new({required String account, required DriveTokenSource token,
         Uri? apiBase, Uri? uploadBase,               // testte yalnızca loopback; verilmezse googleapis
         Duration connectTimeout = const Duration(seconds: 10),
         Duration requestTimeout = const Duration(seconds: 60),
         Duration retryDelay = const Duration(seconds: 2),
         int maxListBytes = 1024 * 1024, int maxFileBytes = BackupCodec.maxFileSize});
  }
  ```
- Token kaynağı `SyncTransportException(consentRequired | googleUnavailable | unauthorized)` atabilir; istemci onu olduğu gibi geçirir.

- [x] **Adım 1: Başarısız testler** (`drive_client_test.dart`, sahte sunucuyla):
  - ilk işlemden önce tek `about` isteği; e-posta büyük-küçük harf farkıyla eşleşir; farklıysa `accountMismatch` ve sunucu hiçbir `files` isteği görmez (Odak 1);
  - `list`: `spaces=appDataFolder`, `trashed=false`, `keykey-sync-` süzgeci, `nextPageToken` ile iki sayfa; `etag` = `md5Checksum`;
  - aynı adda iki dosya: `read` en son değişeni okur; `write` kendi adındaki fazlayı siler; başka adın kopyalarına dokunmaz (Odak 4);
  - `write` yeni dosya: `POST ...?uploadType=resumable` gövdesinde `name` ve `parents: ["appDataFolder"]`, `Location`'a tek `PUT`, istek `fields=id,md5Checksum`; var olan dosya: `PATCH .../files/<id>?uploadType=resumable`;
  - `md5Checksum` farklı ya da yok → `badResponse`; `Location` beklenen sunucuda değil → `badResponse` ve o adrese istek yok;
  - `PUT` sırasında bağlantı kopar → `offline`, sunucudaki eski içerik aynı (Odak 3);
  - yazmadan sonra eski sürümler silinir (`revisions` listesi, en yenisi hariç `DELETE`); sürüm silme 500 dönse de `write` başarılı;
  - 401 → `token(renew: true)` bir kez, sonra başarı; ikinci 401 → `unauthorized`; 403 `storageQuotaExceeded` → `insufficientStorage`; 403 `rateLimitExceeded`, 429, 503 → bir yeniden deneme, sonra `server`; 404 `read` → `notFound`, `delete` → sorun yok; 302 → `redirect`; liste > `maxListBytes`, dosya > `maxFileBytes` → `tooLarge`; zaman aşımı → `offline`; bozuk JSON → `badResponse`;
  - yerel olmayan `http://` `apiBase` → `ArgumentError`;
  - hiçbir `SyncTransportException.toString()` ve hata yolu izin, e-posta ya da dosya kimliği içermez; istekler `User-Agent: KeyKey` taşır, çerez yok.
- [x] **Adım 2:** `flutter test test/core/network/drive_client_test.dart` → FAIL.
- [x] **Adım 3:** `DriveClient`'ı yaz (WebDAV istemcisinin oturum, sınır ve okuma yardımcılarının kalıbıyla; yönlendirme izlenmez, `followRedirects = false`). `network_audit_test.dart`'a dosyayı ekle.
- [x] **Adım 4:** `flutter test` → PASS.
- [x] **Adım 5:** Commit `özellik(senkron): Google Drive istemcisi`.

### Görev 5: Taşıyıcı bağlantısı ve izin kaynağı

> Yapıldı (db04adf). İzin kaynağı ve fabrika `lib/features/sync/application/sync_transports.dart`'ta (`syncTransports`, `driveTokenSource`); Odak 2 testi orada (otomatik eşitleme ekran açmadan `consentRequired`).

**Dosyalar:**
- Oluştur: `lib/features/sync/application/drive_token.dart`, `test/features/sync/drive_token_test.dart`
- Değiştir: `lib/app/bootstrap.dart` (fabrikanın Drive kolu), `lib/features/sync/presentation/sync_screen.dart` (`syncFailureText`'e üç yeni tür), `lib/l10n/*.arb`
- Test: `test/features/sync/sync_controller_test.dart`

**Arayüzler:**
- Üretir: `DriveTokenSource driveTokenSource(DriveAuth auth, String account)`: etkileşimsiz `authorize`; `renew: true` önce son izni `clearToken` ile atar. `DriveConsentRequired` → `SyncTransportException(consentRequired)`, `DriveAuthUnavailable` → `googleUnavailable`, `DriveAuthCancelled`/`DriveAuthFailed` → `unauthorized`.
- Metinler: `syncErrorConsent` "Google Drive erişimi gerekiyor.", `syncErrorAccountMismatch` "KeyKey başka bir Google hesabına bağlanmaya çalıştı. Yeniden bağlan.", `syncErrorGoogleUnavailable` "Bu telefonda Google Play hizmetleri yok."

- [x] **Adım 1: Başarısız testler.** `drive_token_test`: dört eşleme; `renew` önce `clearToken`; `authorize` her zaman `interactive: false` ile çağrılır. `sync_controller_test`: Drive ayarıyla otomatik tetik `consentRequired` alınca durum `failure == consentRequired` ve sahte köprü hiç `interactive: true` görmez (Odak 2).
- [x] **Adım 2:** İlgili testler → FAIL.
- [x] **Adım 3:** Kaynak işlevi, fabrika kolu (`DriveClient(account: s.account, token: driveTokenSource(auth, s.account))`), metinler.
- [x] **Adım 4:** `flutter test` → PASS.
- [x] **Adım 5:** Commit `özellik(senkron): Drive taşıyıcısı senkrona bağlandı`.

### Görev 6: Ekranlar

> Yapıldı (409d862). Drive'da `unauthorized`, `offline`, `server` ve `insufficientStorage` metinleri Google Drive'a göre yazılıyor.

**Dosyalar:**
- Değiştir: `lib/features/sync/presentation/sync_setup_form.dart` (önce yer seçimi; WebDAV alanları ikinci adımda), `lib/features/sync/presentation/sync_screen.dart` (Yer satırı, Yeniden bağlan, kapatma metni), `lib/l10n/*.arb`
- Oluştur: `lib/features/sync/presentation/drive_connect.dart`
- Test: `test/features/sync/sync_screen_test.dart`, `test/features/sync/drive_connect_test.dart`

**Arayüzler:**
- Tüketir: `driveAuthProvider`, `externalActivityGateProvider`, `syncServiceProvider.inspect`, mevcut `_offerJoin` / `_setUpFrom` / `_confirmAndEnable` akışı (iki taşıyıcı ortak kullanır).
- Üretir: `Future<DriveSyncSettings?> connectDrive(WidgetRef ref)`: `chooseAccount` ve `authorize(interactive: true)` `ExternalActivityGate.run` içinde (Görev 0: izin ekranı etkinliği `onStop`'a götürüyor, kapı gerekli); vazgeçilirse `null`.
- Metinler (Türkçe; İngilizcesi aynı anlamda): yer seçimi başlığı "Nereyle eşitlensin?", `Google Drive` / "Google hesabını seçmen yeter", `Kendi sunucum (WebDAV)` / "Nextcloud ya da başka bir WebDAV sunucusu"; Drive açıklama penceresi tasarımdaki maddeler; durum satırı "Yer: Google Drive · <e-posta>" ya da "Yer: <sunucu adı>"; "Yeniden bağlan"; kapatma penceresine "Google erişimi bu telefondan kaldırılmaz; öteki telefonların da erişimini kaldırmak için Google hesabı → Güvenlik → Üçüncü taraf bağlantıları."; Play hizmetleri yokken Drive satırı kapalı ve "Bu telefonda Google Play hizmetleri yok. Kendi sunucunla (WebDAV) eşitleyebilirsin."; birden çok kasa: "Bu Google hesabında birden çok KeyKey kasası var." ve Drive → Ayarlar → Uygulamaları yönet'ten gizli verileri silme açıklaması.

- [x] **Adım 1: Başarısız ekran testleri** (sahte köprü ve sahte servisle):
  - yer seçimi iki seçenek gösterir, Drive üstte; WebDAV mevcut formu açar ve bugünkü testler geçer;
  - Drive: hesap seçimi vazgeçilince hiçbir şey yazılmaz; izin vazgeçilince aynı; başarıda dört klasör durumu bugünkü akışa gider ve kaydedilen ayar `DriveSyncSettings(account: …)`;
  - `chooseAccount` ve etkileşimli `authorize` sürerken `externalActivityGateProvider` `true`; uygulama `paused` olup 3 dakika geçince kasa kilitlenir ve ekran hata göstermeden kapanır (Odak 5);
  - `isAvailable == false` → Drive satırı kapalı ve açıklama görünür, WebDAV açık;
  - açık senkronda Yer satırı; `failure == consentRequired` iken "Yeniden bağlan" görünür, basınca `interactive: true` ve ardından `syncNow` (Odak 2);
  - kurulumdaki **Senkrondan kur** Drive ile en son dosyadan kurar;
  - 320 dp ve %200 yazıyla taşma yok, düğmelerin etiketleri var.
- [x] **Adım 2:** Testler → FAIL.
- [x] **Adım 3:** Ekranlar ve metinler.
- [x] **Adım 4:** `flutter test` → PASS.
- [x] **Adım 5:** Commit `özellik(senkron): Google Drive ile senkron ekranları`.

### Görev 7: Cihazda doğrulama

**Dosyalar:**
- Oluştur: `integration_test/drive_sync_test.dart` (`fake_drive_server.dart`'ı telefonda `127.0.0.1`'de çalıştırır; sahte `DriveAuth` sabit izin döner)

- [x] **Adım 1:** (Yapıldı 2026-11-30: Android 17'de 20 dosyanın hepsi, Android 11'de Drive ve senkron dosyaları geçti.) Entegrasyon testi: iki kasa durumunu Drive taşıyıcısıyla birleştirme, gerçek SQLite ve libsodium; `flutter test integration_test/drive_sync_test.dart -d <emülatör>` Android 17 ve 11'de PASS (önce `flutter test integration_test` hepsi, makine kurallarıyla, tek emülatör).
- [x] **Adım 2:** (2026-11-30: Android 17 ve Android 16 emülatörleri arasında, gerçek Drive ve gerçek ekranlarla yapıldı: Senkrondan kur iki cihazda, iki yönde kayıt ekleme, kalıcı silme yayılıyor ve geri gelmiyor, parola değişikliği geçiyor (eski parola açmıyor, yeni açıyor). İzin Google hesabından kaldırılınca eşitleme "Yeniden bağlan" ile durdu; Yeniden bağlan Google'ın izin ekranını açtı (tek kapsam: kendi yapılandırma verileri) ve eşitleme sürdü. Deneme dosyası proje sahibi Drive'ın gizli uygulama verilerini silince gitti. Android 11'de Google hesabıyla Drive'dan Senkrondan kur ve eşitleme de geçti.) Gerçek kullanıcı yolu, gerçek Drive, Android 17 emülatörü ve Görev 0'daki hesap. Önce Görev 0'dan kalan `keykey-sync-deneme.keykey` ile eşitlemenin bozulmadığına bak, sonra o dosyayı sil. Senkronu Drive ile aç → kayıt ekle → uygulamayı sil, **Senkrondan kur** → kayıt orada; sil → geri gelmez; parola değiştir → öteki "telefon" yeni parolaya geçer; Google hesabından izni kaldır → "Yeniden bağlan" → eşitleme sürer. Android 11'de bağlanma ve bir eşitleme. Adb yalnızca gözlem ve dokunma için.
- [x] **Adım 3:** `logcat-scan.sh` ve `memory-scan.sh` ile izin ve e-posta sızıntısı yok. (Logcat yapıldı 2026-11-30: KeyKey'in kaydında ve cihazın tamamında izin yok, KeyKey'in kaydında e-posta yok. Bellek 2026-11-30: kilitten sonra e-posta ve ana parola yok; izin artıkları kalıyor, bilinen sınır 7'ye ve denetimin Bellek bölümüne yazıldı.)
- [x] **Adım 4:** Commit `test(senkron): Drive senkronunun cihaz testi`.

### Görev 8: Belgeler ve sürüm

**Dosyalar:** `resources/docs/guvenlik-tasarimi.md` (ağ: dört yol, tehdit modeli, otomatik kilit istisnası, yedek sürüm 7, bilinen sınırlar: kaybolan telefon), `resources/docs/senkron.md` (Drive maddesi → `google-drive.md`; "son çare" cümlesi), `resources/docs/kullanim.md` (Senkron bölümü), `resources/site/{gizlilik,privacy,kosullar,terms}.md` (Drive, sınırlı kullanım beyanı; koşulların sürümü artarsa uygulamadaki koşul sürümü de), `resources/google-play/veri-guvenligi.md`, `resources/docs/bagimliliklar.md`, `resources/CHANGELOG.md`, `fastlane/metadata/android/{tr-TR,en-US}/changelogs/<derleme>.txt`, `pubspec.yaml` (`1.14.0+<derleme>`), `resources/yol-haritasi.md` (Faz 2 maddeleri, mimari ağacına `google-cloud/` ve `planlar/`).

- [x] **Adım 0 (proje sahibi):** (Kabul edildi 2026-11-30; `resources/LISANS-EK-IZNI.md`.) `play-services-auth` kapalı kaynak; GPL-3.0'a Google Play hizmetleriyle bağlanmaya izin veren ek izin (madde 7) eklenip eklenmeyeceği proje sahibine sorulur, karar `LICENSE`, README ve bağımlılıklar belgesine işlenir.
- [x] **Adım 1:** Belgeleri güncelle; koşul sürümü artırıldıysa ilk açılışta yeniden sorulduğunu sabitleyen mevcut test geçer.
- [x] **Adım 2:** `python3 resources/scripts/check-fastlane.py` ve bütün kontroller temiz.
- [x] **Adım 3:** Commit `belge: Google Drive senkronu belgelere işlendi` ve `altyapı: sürüm 1.14.0`.

### Görev 9: Son inceleme ve faz kapanışı

- [x] **Adım 1:** (Yapıldı 2026-11-30: güvenlik açığı yok; 9 bulgunun 8'i düzeltildi: sürüm budama `headRevisionId`'ye bakıyor, yükleme 201'i kabul ediyor, senkron dosyasının sürüm sınırı kendi sürümü, Play hizmetleri işleri 30 saniye, hesap uyuşmazlığında Yeniden bağlan yok, yeniden bağlanma hatası bildiriliyor, hesap adı ilk izinde de küçük harf, Pigeon sonucu köprüden çıkmıyor, gizlilik metni. Her okumada klasörün yeniden listelenmesi bilerek bırakıldı: yalnızca birkaç istek fazlası. Düzeltmeden sonra gerçek Drive'a yazma Android 17'de denendi; son kodla Android 17'de 20 entegrasyon dosyasının hepsi geçti, cihazın tamamının günlüğü temiz.) Proje sahibine haber ver, sonra yüksek eforlu taze bir alt ajanla bütün dalın incelemesi (tasarım + plan + fark). Bulguları düzelt.
- [ ] **Adım 2 (proje sahibi, Play Console açılınca):** Play imza anahtarının istemcisi (`resources/google-cloud/oauth.md` 3. bölüm).
- [ ] **Adım 3:** Play dahili test kanalından kurulan 1.14.0 ile proje sahibinin telefonunda Drive: bağlan, eşitle, ikinci cihaz ya da emülatörle karşılıklı kayıt.
- [ ] **Adım 4:** Faz 1 `main`'e birleştikten sonra `main`'i dala al, PR `Faz 2: Google Drive senkronu` (`Closes #8`), CI yeşil ve bütün kontroller bitince birleştir; faz sonu temizliği (`CLAUDE.md`).
