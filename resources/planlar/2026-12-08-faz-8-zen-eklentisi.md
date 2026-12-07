# Faz 8: Zen eklentisi, uygulama planı

> Uygulama: satır içi (benim), son inceleme taze bir alt ajanla. Adımlar `- [ ]` ile izlenir.

**Amaç:** Zen'de giriş kutusunun altında KeyKey'in öneri listesi; kayıt sayfaya doğrudan, yalnızca kendi sitesinde doldurulur. Bilgisayarda kasa, bilgisayar kullanıldığı sürece açık kalır.

**Mimari:** Manifest V3 eklentisi (`extension/`) ↔ Zen'in başlattığı `keykey-tarayici.exe` (stdin/stdout ↔ adlandırılmış boru aktarıcısı) ↔ `keykey.exe`'deki boru sunucusu (C++, yalnızca aktarır ve bağlananı denetler) ↔ Dart'taki `BrowserBridge` (mesajları yorumlar, eşleştirir, kayıt gönderir).

**Teknoloji:** Flutter/Dart, Pigeon 30, Win32 (adlandırılmış boru, `GetLastInputInfo`), Firefox WebExtensions (Zen 1.25, Firefox 161 tabanı), `node --test`.

**Tasarım:** [`docs/tarayici-eklentisi.md`](../docs/tarayici-eklentisi.md).

## Genel kısıtlar

- Eklenti kimliği `keykey@aaudraa.github.io`; yerel köprü adı `io.github.aaudraa.keykey`; kayıt anahtarı `HKCU\Software\Mozilla\NativeMessagingHosts\io.github.aaudraa.keykey` (Zen'in `NativeManifests.sys.mjs`'i bu yolu okur, 2026-12-07'de denetlendi).
- Boru `\\.\pipe\keykey-tarayici-<oturum SID'i>`, yalnızca aynı kullanıcı, `PIPE_REJECT_REMOTE_CLIENTS`; mesaj en çok 64 KB, 4 baytlık küçük-sonlu uzunluk öneki (Firefox'un biçimi, borunun iki yanında da aynı).
- Mesajlarda `v: 1`. Eklentinin istekleri yalnızca `hello`, `suggest`, `fill`, `choose`, `unlock`; KeyKey'in istekleri `context`, `fillNow`; bildirim `vault`.
- Öneri yalnızca `https` kökenlere ve `http://localhost`'a. Geçici anahtarlar köken başına, 2 dakika ya da kilide kadar.
- Store (MSIX) paketinde köprü yok; yalnızca kurulum dosyası sürümü.
- Sürüm `1.20.0+28`.

## İnceleme odağı

1. Sekme kısayol ile doldurma arasında başka siteye geçerse: hiçbir şey doldurulmaz (`originChanged`).
2. Sayfa öneri çerçevesini saydamlaştırıp tıklatırsa: tıklama sayılmaz.
3. KeyKey kapalıyken ya da kilitliyken kutuya tıklanırsa: liste ya hiç açılmaz (KeyKey kapalı) ya da "kilitli" der; Zen yavaşlamaz.
4. Arama, mesaj ve yorum kutularında liste açılmaz.
5. Bilgisayar boştayken kilit: uyku ve Win+L bugünkü gibi hemen; boşta süresi dolunca pencere açık olsa da kilitlenir.

---

### Görev 1: Bilgisayarda kilit (boşta kalınca)

**Dosyalar:** `pigeons/platform_api.dart` (`DesktopApi.idleMilliseconds()`), `windows/runner/desktop_api.cpp`, `lib/core/platform/desktop_settings.dart` (`DesktopLock` enum: `onHide`, `idle5`, `idle15`, `idle30`, `idle60`; varsayılan `idle15`), `lib/features/lock/presentation/auto_lock_scope.dart`, Ayarlar → Kilit (Windows), l10n, testler.

- [ ] Testler: `DesktopSettings` okuma/yazma (bilinmeyen değer → `idle15`); `AutoLockScope` masaüstünde `idle*` kipinde gizlenince kilitlemez, `idleMilliseconds` süreyi geçince kilitler, pencere olayları (Win+L) yine kilitler; `onHide` kipinde bugünkü davranış ve 2 dakika.
- [ ] Uygulama: masaüstü `idle*` kipinde 30 saniyede bir `idleMilliseconds()` sorulur; KeyKey penceresinin 5 dakikalık dokunmama kilidi bu kipte bilgisayarın boşta süresiyle yer değiştirir.
- [ ] Ayarlar ekranı, belgeler (güvenlik tasarımı "Otomatik kilit", Windows), commit.

### Görev 2: Yerel köprü ve boru sunucusu (C++)

**Dosyalar:** `windows/browser_host/` (yeni CMake hedefi `keykey-tarayici`, konsol alt sistemi, pencere açmaz), `windows/runner/browser_pipe.{h,cpp}` (sunucu), `windows/runner/CMakeLists.txt`, `windows/CMakeLists.txt` (kurulum klasörüne kopyalama), Pigeon: `BrowserApi.send(int connection, String json)`, `BrowserEventsApi.onMessage(int connection, String json)`, `onConnection(int connection, bool open)`, `BrowserApi.registerHost()`.

- [ ] Köprü: stdin'den çerçeve oku → boruya yaz; borudan oku → stdout'a yaz; biri kapanınca çık. Boruya bağlanamazsa (KeyKey kapalı) hemen çıkar.
- [ ] Sunucu: bağlananın yolu `<keykey.exe klasörü>\keykey-tarayici.exe` ve onun üst süreci `zen.exe` ya da `firefox.exe` değilse bağlantı kapanır. Mesajlar Dart'a ve Dart'tan aktarılır; gönderilen tampon `SecureZeroMemory`.
- [ ] `registerHost`: açılışta `%LOCALAPPDATA%\aaudraa\KeyKey\tarayici\io.github.aaudraa.keykey.json` yazılır (yol, `allowed_extensions`) ve kayıt anahtarı ona gösterilir; kurulum dosyası sürümünde ve yalnızca exe varsa. Kaldırıcı anahtarı ve dosyayı siler.
- [ ] Windows entegrasyon testi: köprüyü başlatıp `hello` gönder, Dart'ta mesajı al, yanıtı köprünün stdout'undan oku; yanlış yoldaki bir istemci reddedilir.

### Görev 3: Dart köprüsü

**Dosyalar:** `lib/features/autofill/application/browser_bridge.dart`, `lib/features/autofill/domain/browser_messages.dart`.

- [ ] `suggest`: köken → `DomainName`/PSL ile `matchLogins` web kuralı; kasa kilitliyse `locked`; geçici anahtarlar (rastgele 16 bayt, base64url) köken ve kayıt kimliğine bağlı.
- [ ] `fill`: anahtar, köken ve eşleşme yeniden denetlenir; `fillNow` yalnızca o bağlantıya; son seçim kaydedilir.
- [ ] `choose`: seçim penceresi web hedefiyle açılır; `unlock`: pencere öne, kilit ekranı. Kilit açılınca ve kilitlenince `vault` bildirimi.
- [ ] Kısayol: hedef `zen.exe`/`firefox.exe` ve bağlantı varsa `context` (400 ms); yanıt gelirse hedef web hedefi olur, doldurma `fillNow` ile.
- [ ] Testler (sahte bağlantıyla): eşleşmeyen kökende ad gizli; kilitliyken `locked`; süresi geçmiş anahtar reddedilir; başka kökenle `fill` reddedilir; `http` kökende öneri yok; kısayolda yanıt yoksa tuşla yazma.

### Görev 4: Eklenti

**Dosyalar:** `extension/manifest.json`, `background.js`, `content.js`, `fields.js` (saf kutu kuralları, testlenebilir), `suggest.html`, `suggest.js`, `suggest.css`, `icons/`, `extension/test/*.test.mjs`.

- [ ] `fields.js`: giriş kutusu mu (parola kutusu; formunda parola kutusu olan yazı kutusu; `autocomplete` `username`/`email` ya da `type=email`; arama, mesaj ve gizli kutular değil), doldurulacak kutular, kutu türü.
- [ ] `content.js`: odaklanınca `suggest`; öneri çerçevesini kutunun altına yerleştirir; `fillNow`'da `location.origin` denetimi, değer ve `input`/`change` olayları; `context` sorusuna odaklı kutusu varsa yanıt.
- [ ] `suggest.js`: liste, ok tuşları, Enter, Esc; tıklama tuzağı denetimi (görünürlük, ilk 300 ms, `isTrusted`).
- [ ] `background.js`: `connectNative`, kopunca 5 saniyede bir yeniden dener; mesajları sekme ve çerçeveye yönlendirir.
- [ ] `node --test extension/test`; CI'ya "Eklenti testleri" adımı; yayın zincirinde imzasız `keykey-zen-<sürüm>.zip` (imzalı `.xpi` proje sahibinin anahtarı gelince).

### Görev 5: Ayarlar, kurulum, belgeler, deneme

- [ ] Ayarlar → Otomatik doldurma (Windows): eklenti bağlı mı, kurulum adımları.
- [ ] Inno Setup: köprü exe'si, kaldırıcıda kayıt anahtarı; `check-windows-release.ps1` beklenen dosya listesi.
- [ ] Belgeler: güvenlik tasarımı (Tarayıcı eklentisi bölümü, bilinen sınırlar), kılavuz, gizlilik, değişiklik günlüğü, yol haritası.
- [ ] Uçtan uca: `web-ext run` ile Zen'de tek kullanımlık profil ve yerel test sayfası.
- [ ] Taze alt ajanla son inceleme, bulgular; PR.
