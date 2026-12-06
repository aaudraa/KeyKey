# Faz 5: Senkronu durdurma ve ayarlar — uygulama planı

> **Ajanlar için:** Bu plan görev görev uygulanır (superpowers:executing-plans, ana oturumda). Adımlar `- [ ]` kutularıyla izlenir.

**Amaç:** Kaldır ve "Bütün cihazlarda kapat" öteki cihazları gerçekten durdursun, istenirse kasalarını silsin; Ayarlar ekranı anlaşılır bölümlere ayrılsın.

**Mimari:** Senkron klasörüne kasa anahtarından türetilen ayrı bir anahtarla şifreli "dur" notları (`keykey-dur-<cihaz>.keykey`, `keykey-dur-hepsi.keykey`) yazılır. Her eşitleme, hiçbir şey indirmeden önce bu cihaza ait geçerli ve taze bir not arar; bulursa `SyncStoppedException` ile durur, kontrolcü senkronu kapatır ve gerekirse kasayı siler. Tazelik, notun hedef cihazın son dosyasının `createdAt` değerini taşıması ve cihazın bunu kendi `senkron-acildi` anıyla karşılaştırmasıyla sağlanır.

**Teknoloji:** Flutter, Riverpod, drift, sodium (HKDF-SHA256, XChaCha20-Poly1305).

**Tasarım:** [`resources/docs/senkron-durdurma.md`](../docs/senkron-durdurma.md). Plan ondan türer; ikisi birlikte okunur.

## Genel kurallar

- Sürüm `1.17.0+25`. CHANGELOG'da bölüm "Yayımlanmamış" başlığıyla birikir, yayında `1.17.0` olur.
- Senkron dosyasının, yedeğin ve ayar kaydının biçim sürümleri **değişmez**.
- Not anahtarı: HKDF bağlamı `keykey/v1/sync-stop`; AD alanları `keykey/v1/sync-stop`, `vaultId`, dosya adı (`buildAssociatedData`). Biçim: sürüm baytı `1` ‖ 24 bayt nonce ‖ şifreli metin.
- Cihaz sırları: `senkron-acildi`, `senkron-durdu` (`DeviceSecretCipher` ile).
- Metinler Türkçe ve İngilizce (`lib/l10n/app_tr.arb`, `app_en.arb`), kod adları İngilizce, yorumlar Türkçe.
- Her görevin sonunda: `dart format --output=none --set-exit-if-changed lib test integration_test`, `flutter analyze`, ilgili testler; commit biçimi `<tür>(<alan>): <açıklama>`, `Refs #20`.
- Ağ kodu beş dosyada kalır (`network_audit_test`); yeni ağ kodu yazılmaz.

## İnceleme odağı

1. **Sunucunun eski notu geri koyması:** senkron yeniden açıldıktan sonra konan eski not hedef cihazı durdurmamalı ve hiçbir cihazın kasasını silmemeli. Test: Görev 4, "eski not geri konunca durmuyor".
2. **Kapatan cihazın kendi verisi:** "hepsini kapat + sil" diyen cihaz kendi kasasını silmemeli (kendi dosyası `targets`'a girmez, `hepsi` notunu kendisi görmez çünkü ayarı önce silinir). Test: Görev 5, "kapatan cihaz hedeflerde yok".
3. **Okunamayan hedef dosya:** Kaldır'da hedefin dosyası açılamıyorsa (daha yeni sürüm, bozuk) not yazılmaz, yalnızca dosya silinir ve kullanıcıya cihazın durdurulamayacağı söylenir. Test: Görev 5, "açılamayan hedefte yalnızca dosya siliniyor".
4. **Kilitlenirken gelen durma:** eşitleme sürerken kasa kilitlenirse durma yine uygulanmalı ya da bir sonraki açılışta not yine görülmeli; yarım kalmış ayar silmesi kasayı bozmamalı. Test: Görev 6, "kilitlenince durma bir sonraki eşitlemede uygulanıyor".
5. **Silinen kasadan sonra otomatik doldurma:** Android'in doldurma motoru boşaltılmış kasayı "kurulmamış" görmeli, çökmemeli. Test: Görev 7, "boşaltılan kasanın üst bilgisi yok".

---

### Task 1: Taşıyıcılar `keykey-` önekli dosyaları görüyor

**Dosyalar:**
- Değiştir: `lib/core/network/sync_transport.dart` (list belgesi), `lib/core/network/webdav_client.dart:40,348`, `lib/core/network/drive_client.dart:55,269,291`
- Test: `test/core/network/webdav_client_test.dart`, `test/core/network/drive_client_test.dart`, `test/features/sync/sync_service_test.dart`

**Arayüzler:**
- Üretir: `SyncTransport.list()` artık `keykey-*.keykey` döndürür (önek `keykey-`, sonek `.keykey`, `/` yok). `SyncService` senkron dosyalarını yine `_name` deseniyle süzer.

- [ ] **Adım 1: Başarısız testler**
  - WebDAV: klasörde `keykey-sync-a1b2c3.keykey`, `keykey-dur-hepsi.keykey`, `notlar.txt` varken `list()` ilk ikisini döndürür.
  - Drive: sahte sunucuda aynı üç dosya; `list()` ilk ikisini döndürür; sorgu `name contains 'keykey-'`; `write('keykey-dur-a1b2c3.keykey', …)` iki kez çağrılınca sunucuda tek dosya kalır; `delete` var olan notu siler; `read` notu okur.
  - Servis: klasörde yalnızca `keykey-dur-hepsi.keykey` varken `inspect` `FolderEmpty` döndürür; `sync` notu indirmeye ya da birleştirmeye çalışmaz (bu görevde not henüz anlamlı değil, yalnızca senkron dosyası sayılmaz).
- [ ] **Adım 2:** `flutter test test/core/network test/features/sync/sync_service_test.dart` → yeni testler düşer.
- [ ] **Adım 3:** İki istemcide `_filePrefix = 'keykey-'`; `sync_transport.dart`'taki belge "Klasörün doğrudan içindeki `keykey-*.keykey` dosyaları." olur. `SyncService.inspect` ve `sync` zaten `_name` ile süzüyor; dokunma.
- [ ] **Adım 4:** Testler geçer; `network_audit_test` geçer.
- [ ] **Adım 5:** Commit `düzeltme(senkron): taşıyıcılar keykey- önekli dosyaları görüyor`.

### Task 2: Dur notu ve şifrelemesi

**Dosyalar:**
- Oluştur: `lib/features/sync/data/sync_stop_note.dart`
- Test: `test/features/sync/sync_stop_note_test.dart`

**Arayüzler:**
- Üretir:
  ```dart
  final class SyncStopNote {
    const new({required String by, String? byName, required DateTime at,
      required bool wipe, required Map<String, DateTime> targets});
    static const allFileName = 'keykey-dur-hepsi.keykey';
    static String fileNameFor(String device); // 'keykey-dur-$device.keykey'
    static final RegExp deviceFile; // ^keykey-dur-([0-9a-f]{6})\.keykey$
  }
  final class SyncStopNoteCipher {
    factory(SodiumSumo sodium, SecureKey vaultKey, Uint8List vaultId);
    static const context = 'keykey/v1/sync-stop';
    Uint8List seal(String fileName, SyncStopNote note);
    SyncStopNote? open(String fileName, Uint8List blob); // bozuk, başka kasa, başka ad, bilinmeyen sürüm, geçersiz JSON → null
    void dispose();
  }
  ```
  JSON: `{"v":1,"by":"a1b2c3","byName":"Telefon"|null,"at":<ms>,"wipe":false,"targets":{"b2c3d4":<ms>}}`. `by` ve `targets` anahtarları `SyncInfo.devicePattern`'e uymalı; uymayan not `null`.

- [ ] **Adım 1: Başarısız testler** (`sync_stop_note_test.dart`): gidiş-dönüş tüm alanları korur; başka `vaultId` ile açılmaz; başka dosya adıyla açılmaz; `DeviceSecretCipher` anahtarıyla şifrelenmiş veri açılmaz; ilk bayt `2` → `null`; `{"v":2}` → `null`; `targets` anahtarı `XYZ` → `null`; `fileNameFor('a1b2c3') == 'keykey-dur-a1b2c3.keykey'`.
- [ ] **Adım 2:** Testler düşer.
- [ ] **Adım 3:** `DeviceSecretCipher` kalıbıyla yaz (HKDF expand 32 bayt, `aeadXChaCha20Poly1305IETF`, `buildAssociatedData(['keykey/v1/sync-stop', vaultId, fileName])`). Düz metin `sodium_pad` gerekmez (içerik gizli değil, yalnızca bütünlük).
- [ ] **Adım 4:** Testler geçer.
- [ ] **Adım 5:** Commit `özellik(senkron): şifreli dur notu`.

### Task 3: Cihaz işaretleri (`senkron-acildi`, `senkron-durdu`)

**Dosyalar:**
- Oluştur: `lib/features/sync/data/sync_marks.dart`
- Test: `test/features/sync/sync_marks_test.dart`

**Arayüzler:**
- Üretir:
  ```dart
  final class SyncStopped { const new({required String by, String? byName, required DateTime at}); }
  class SyncMarks {
    new({required VaultStore store, required VaultSession session, required SodiumSumo sodium});
    static const enabledName = 'senkron-acildi';
    static const stoppedName = 'senkron-durdu';
    Future<DateTime?> readEnabledAt();
    Future<void> writeEnabledAt(DateTime at);
    Future<SyncStopped?> readStopped();
    Future<void> writeStopped(SyncStopped value);
    Future<void> clearStopped();
  }
  final syncMarksProvider = Provider<SyncMarks Function(VaultSession)>(...);
  ```
  Kalıp: `RecentRecordsStore` (çözülemeyen ya da bozuk satır `null`).

- [ ] **Adım 1: Başarısız testler:** yazılan zaman okunur (ms hassasiyetinde); satır yoksa `null`; başka kasanın oturumuyla `null`; `writeStopped`/`readStopped` gidiş-dönüş; `clearStopped` sonrası `null`.
- [ ] **Adım 2–4:** düşer, yaz, geçer.
- [ ] **Adım 5:** Commit `özellik(senkron): senkronun açıldığı an ve durma bilgisi cihaz sırrında`.

### Task 4: Eşitlemede not denetimi

**Dosyalar:**
- Değiştir: `lib/features/sync/application/sync_service.dart` (`sync`, yeni istisna)
- Test: `test/features/sync/sync_service_test.dart`

**Arayüzler:**
- Tüketir: `SyncStopNote`, `SyncStopNoteCipher` (Görev 2), `SyncMarks.readEnabledAt` (Görev 3; servis `_store`, `_sodium` ve oturumla kendisi kurar).
- Üretir:
  ```dart
  final class SyncStoppedException implements Exception {
    const new({required SyncStopNote note, required bool wipe});
  }
  ```
  `sync(...)` listeden hemen sonra denetler: önce `fileNameFor(_device)`, sonra `allFileName`. Geçerlilik:
  - not açılmazsa → yok say, sıradakine bak;
  - `targets[_device]` varsa: `enabledAt == null || !targets[_device].isBefore(enabledAt)` ise geçerli; değilse yok say;
  - `targets[_device]` yoksa: cihaz notu ise yok say; `hepsi` notu ise geçerli ama `wipe = false`.
  Geçerliyse sırasıyla (her biri hata yutularak) kendi senkron dosyasını ve kendi cihaz notunu siler, sonra `SyncStoppedException(note: n, wipe: n.wipe && targets[_device] != null)` fırlatır. Hiçbir şey indirilmez, birleştirilmez, yüklenmez.

- [ ] **Adım 1: Başarısız testler:**
  - "kendi notu olan cihaz duruyor": not yazılı, `sync` `SyncStoppedException` fırlatır; kasa değişmedi; klasörde kendi dosyası ve kendi notu yok.
  - "hepsi notu duruyor, notu silinmiyor": `keykey-dur-hepsi.keykey` kalır.
  - "eski not geri konunca durmuyor": `targets[a1b2c3]` = enabledAt − 1 sn → eşitleme normal sürer.
  - "sır yoksa not geçerli": `senkron-acildi` yok → durur.
  - "hedeflerde olmayan cihaz hepsi notunda yalnızca durur": `wipe: true`, cihaz `targets`'ta yok → `exception.wipe == false`.
  - "başka cihazın notu, başka kasanın notu, bozuk not durdurmuyor".
  - "silme başarısız olsa da duruyor": sahte taşıyıcıda `delete` hata verir → yine `SyncStoppedException`.
- [ ] **Adım 2–4:** düşer, yaz, geçer.
- [ ] **Adım 5:** Commit `özellik(senkron): eşitleme bu cihaza ait dur notunda duruyor`.

### Task 5: Kaldır, Bütün cihazlarda kapat, notları temizleme (servis)

**Dosyalar:**
- Değiştir: `lib/features/sync/application/sync_service.dart` (`removeDevice` imzası, yeni yöntemler)
- Test: `test/features/sync/sync_service_test.dart`

**Arayüzler:**
- Üretir:
  ```dart
  enum RemoveOutcome { stopped, fileOnly }
  final class CloseEverywhereOutcome { const new({required bool notified, required bool allDeleted}); }
  Future<RemoveOutcome> removeDevice(VaultSession session, SyncSettings settings, String device, {required bool wipe});
  Future<CloseEverywhereOutcome> closeEverywhere(VaultSession session, SyncSettings settings, {required bool wipe});
  Future<void> clearStopNotes(SyncSettings settings); // dur-<bu cihaz> ve dur-hepsi; hata fırlatır
  ```
  - `removeDevice`: hedefin dosyasını okuyup açar (`_codec.parse` + `_codec.open`), `createdAt`'ı alır; açılamazsa (`InvalidBackupException`, `NewerBackupException`, `CryptoException`, `notFound`) yalnızca dosyayı siler, `fileOnly` döner. Açılırsa not yazar (`by: _device`, `byName: _deviceName()`, `at: _now()`, `targets: {device: createdAt}`), sonra dosyayı siler, `stopped` döner. Not yazılamazsa (`SyncTransportException`) dosyaya dokunmaz, istisnayı fırlatır.
  - `closeEverywhere`: listeler; kendi dosyası dışındaki her senkron dosyasını açıp `targets`'a koyar (açılamayanı atlar); `hepsi` notunu yazar. Yazılamazsa hiçbir şey silmez, `notified: false, allDeleted: false` döner. Yazılırsa bütün `keykey-sync-*` ve `keykey-dur-<cihaz>` dosyalarını siler; biri silinemezse `allDeleted: false`.
- Çağıranlar Görev 8 ve 9'da güncellenir; bu görevde `sync_devices.dart` ve `sync_screen.dart` yalnızca yeni imzayla derlenecek kadar değişir (`wipe: false`).

- [ ] **Adım 1: Başarısız testler:**
  - "Kaldır not yazıyor ve dosyayı siliyor"; notun `targets` değeri hedef dosyanın `createdAt`'ı.
  - "açılamayan hedefte yalnızca dosya siliniyor" → `fileOnly`, not yok.
  - "not yazılamazsa dosya silinmiyor".
  - "hepsini kapat bütün senkron dosyalarını ve cihaz notlarını siliyor, hepsi notu kalıyor".
  - "kapatan cihaz hedeflerde yok".
  - "hepsi notu yazılamazsa hiçbir dosya silinmiyor".
  - "clearStopNotes iki notu siliyor, başkasınınkine dokunmuyor".
  - Uçtan uca (iki sahte cihaz, tek klasör): A, B'yi `wipe: true` ile kaldırır → B'nin `sync`'i `wipe: true` ile durur; B `clearStopNotes` + yeniden açar (`writeEnabledAt` şimdi) → klasöre eski notu geri koy → B durmaz.
- [ ] **Adım 2–4:** düşer, yaz, geçer.
- [ ] **Adım 5:** Commit `özellik(senkron): Kaldır ve Bütün cihazlarda kapat not yazıyor`.

### Task 6: Kontrolcü durmayı uyguluyor

**Dosyalar:**
- Değiştir: `lib/features/sync/application/sync_controller.dart` (`_run`), `lib/features/sync/application/sync_merger.dart` (yeni `SyncIssue`), `lib/app/app_shell.dart:215` (iletinin metni)
- Test: `test/features/sync/sync_controller_test.dart`

**Arayüzler:**
- Tüketir: `SyncStoppedException` (Görev 4), `SyncMarks` (Görev 3), `VaultController.erase()` (Görev 7; bu görevde `wipe` dalı Görev 7'den sonra bağlanır, önce yalnızca durma).
- Üretir: `final class StoppedByDevice extends SyncIssue { const new(this.name); final String name; }` (ad yoksa cihaz kimliği).
  `_run` içinde `on SyncStoppedException catch (e)` → `_applyStop(e)`: ayarı sil (`setSync(null)`), Drive ise `driveAuth.forget(account)`, `wipe` ise `vault.erase()` (Görev 7), değilse `SyncMarks.writeStopped(...)` ve `_notices.add(StoppedByDevice(...))`; durum `SyncStatus(enabled: false)`.
- [ ] **Adım 1: Başarısız testler:** durunca ayar `null`; sahte `DriveAuth.forget` çağrıldı; `readStopped()` adı taşır; `consumeNotice()` `StoppedByDevice('Telefon')` döner; "kilitlenince durma bir sonraki eşitlemede uygulanıyor" (servis durma fırlatırken kasa kilitlenir → ayar silinmemiş olabilir, ama not klasörde kaldığı için sonraki açılışta yine durur).
- [ ] **Adım 2–4:** düşer, yaz, geçer.
- [ ] **Adım 5:** Commit `özellik(senkron): duran cihaz senkronu kapatıyor ve nedenini söylüyor`.

### Task 7: Kasanın silinmesi

**Dosyalar:**
- Değiştir: `lib/core/storage/vault_store.dart` (`eraseVault`), `lib/core/vault/vault_service.dart` (`eraseVault`), `lib/features/lock/application/vault_controller.dart` (`erase`), `lib/app/bootstrap.dart` (bayrak deposu), `lib/features/onboarding/presentation/onboarding_screen.dart` (bilgi kutusu)
- Oluştur: `lib/features/onboarding/data/remote_wipe_notice.dart`
- Test: `test/core/storage/vault_store_test.dart`, `test/features/lock/vault_controller_test.dart`, `test/features/onboarding/onboarding_test.dart` (var olan dosya adlarına uy)

**Arayüzler:**
- Üretir:
  ```dart
  Future<void> VaultStore.eraseVault(); // tek işlemde vault_meta, records, tombstones, biometric_slot, device_secrets, unlock_state satırlarını siler (secure_delete açık)
  Future<void> VaultService.eraseVault(); // store.eraseVault, sonra _biometric?.deleteKey() (hata yutulur)
  Future<void> VaultController.erase(); // kilit dinleyicileri, oturumu kapat, eraseVault, state = VaultNotSetUp()
  abstract interface class RemoteWipeNoticeStore { Future<bool> read(); Future<void> write(); Future<void> clear(); }
  final remoteWipeNoticeProvider = NotifierProvider<RemoteWipeNotice, bool>(...); // bootstrap dosyalı depoyu verir (`${directory.path}/uzaktan-silindi`), testlerde bellekte
  ```
  Kontrolcü `wipe` dalında önce `RemoteWipeNotice.set()` (dosyaya yazar), sonra `erase()`. Kurulum ekranı bayrak varken üstte "Bu cihazdaki kasa başka bir cihazdan silindi." kutusunu gösterir; kasa kurulunca ya da senkrondan kurulunca bayrak silinir.
- [ ] **Adım 1: Başarısız testler:** `eraseVault` sonrası `readHeader()` `null`, kayıt, silme kaydı, cihaz sırrı, parmak izi yuvası yok ("boşaltılan kasanın üst bilgisi yok"); `VaultController.erase` sonrası durum `VaultNotSetUp` ve kilit dinleyicileri çağrıldı; sahte biyometri köprüsünde `deleteKey` çağrıldı; kurulum ekranı bayrakla metni gösterir, bayraksız göstermez; Görev 6'nın kontrolcü testine "wipe notu kasayı siliyor" eklenir.
- [ ] **Adım 2–4:** düşer, yaz, geçer.
- [ ] **Adım 5:** Commit `özellik(kasa): başka cihazdan istenince kasa siliniyor`.

### Task 8: Açma yolları notları temizliyor ve açılış anını yazıyor

**Dosyalar:**
- Değiştir: `lib/features/sync/presentation/sync_setup_form.dart:289` (`_enable`), `lib/features/backup/presentation/restore_screen.dart:154` (`_restoreNew`), `lib/features/sync/presentation/sync_join_screen.dart:60`
- Test: `test/features/sync/sync_screen_test.dart`, `test/features/sync/sync_join_test.dart`, restore ekranı testi

**Arayüzler:**
- Tüketir: `SyncService.clearStopNotes` (Görev 5), `SyncMarks.writeEnabledAt`, `clearStopped` (Görev 3), `RemoteWipeNotice.clear()` (Görev 7).
- Sıra: (onaydan sonra) `clearStopNotes` → başarısızsa hata göster, dur → ayar ya da kasa yaz → oturum varken `writeEnabledAt(now)` ve `clearStopped()` → oturumu aç / `setSync` → ilk eşitleme. `_enable`'da oturum zaten açık: `writeEnabledAt` `setSync`'ten önce. `_restoreNew` ve katılmada: oturum kurulduktan sonra, `openRestored` / `replaceSession`'dan önce.
- [ ] **Adım 1: Başarısız testler:** her üç yolda: klasördeki `dur-<bu cihaz>` ve `dur-hepsi` silinir, başkasınınki kalır; `readEnabledAt()` dolu; `clearStopNotes` hata verince ayar yazılmaz ve hata metni görünür; vazgeçilince notlar silinmez.
- [ ] **Adım 2–4:** düşer, yaz, geçer.
- [ ] **Adım 5:** Commit `özellik(senkron): senkron açılırken eski dur notları siliniyor`.

### Task 9: Pencereler ve durma bilgisi (arayüz)

**Dosyalar:**
- Değiştir: `lib/features/sync/presentation/sync_devices.dart` (`_remove`), `lib/features/sync/presentation/sync_screen.dart` (`_confirmTurnOff`, kapatma), `lib/features/sync/presentation/sync_setup_form.dart` (üstte durma kutusu), `lib/app/app_shell.dart` (ileti), `lib/l10n/app_tr.arb`, `lib/l10n/app_en.arb`
- Test: `test/features/sync/sync_screen_test.dart`

**Metinler** (TR; EN aynı anlamda):
- `syncRemoveBody`: "Bu cihaz bir sonraki eşitlemesinde senkronu kapatır ve dosyası sunucudan silinir. Cihaz kasasını açıp internete bağlanmazsa durmaz; kesin durdurmak için Google hesabından KeyKey'in iznini kaldır ya da sunucuda o cihazın uygulama parolasını iptal et."
- `syncKeepData`: "Cihazdaki verileri koru" · `syncWipeData`: "Cihazdaki verileri sil"
- `syncWipeDataHelp`: "Cihaz durduğunda kasası (kayıtlar, ayarlar, parmak izi ya da Windows Hello) silinir ve ilk kurulum ekranına döner. Seçtiğin klasördeki otomatik yedekler silinmez."
- `syncRemoveWipeConfirm`: "Kaldır ve verileri sil"
- `syncRemoveFileOnly`: "Cihazın dosyası silindi, ama cihaz okunamadığı için durdurulamadı."
- `syncTurnOffEverywhere`: "Bütün cihazlarda kapat" · `syncTurnOffEverywhereHelp`: "Öteki cihazlar bir sonraki eşitlemelerinde senkronu kapatır. Her cihazdaki kayıtlar o cihazda kalır."
- `syncWipeOthers`: "Öteki cihazlardaki verileri sil" · `syncKeepOthers`: "Öteki cihazlardaki verileri koru"
- `syncTurnOffNotNotified`: "Senkron kapatıldı; öteki cihazlara haber verilemedi."
- `syncTurnOffSomeLeft`: "Senkron kapatıldı; sunucudaki bazı dosyalar silinemedi."
- `syncStoppedBy`: "Senkron {device} cihazından kapatıldı" · `syncStoppedAt`: "{date}" (var olan tarih biçimiyle)
- `remoteWipeNotice`: "Bu cihazdaki kasa başka bir cihazdan silindi."

Davranış: Kaldır penceresinde iki seçenekli `SegmentedButton` ya da radyo (varsayılan koru); "sil" seçilince onay düğmesi `syncRemoveWipeConfirm` ve yıkıcı renk. Kapatma penceresinde "Bütün cihazlarda kapat" kutusu; işaretlenince dosya kutusu işaretli ve devre dışı, altında koru/sil seçeneği. Senkron kapalıyken `SyncMarks.readStopped()` doluysa kurulum formunun üstünde bilgi kutusu (`syncStoppedBy` + tarih, ✕ ile `clearStopped`). `app_shell` `StoppedByDevice` iletisini `syncStoppedBy` ile gösterir.
- [ ] **Adım 1: Başarısız testler:** Kaldır penceresinde varsayılan koru, sil seçilince düğme metni değişir ve `removeDevice(..., wipe: true)` çağrılır; `fileOnly` sonucu `syncRemoveFileOnly` iletisi; kapatma penceresinde kutu işaretlenince dosya kutusu kilitli ve `closeEverywhere(wipe: …)` çağrılır; `notified: false` → `syncTurnOffNotNotified`; durma kutusu görünür ve ✕ ile kaybolur; ekran okuyucu etiketleri (seçenekler `Semantics` ile seçili/seçili değil okunur).
- [ ] **Adım 2–4:** düşer, yaz (`flutter gen-l10n` arb'den), geçer.
- [ ] **Adım 5:** Commit `özellik(senkron): Kaldır ve kapatma pencerelerinde verileri koru ya da sil`.

### Task 10: Ayarlar ekranının bölümleri

**Dosyalar:**
- Değiştir: `lib/features/settings/presentation/settings_screen.dart`, `lib/features/backup/presentation/backup_section.dart` (içe/dışa aktarma satırları ayrılır), `lib/features/sync/presentation/sync_screen.dart:138` (başlık), `lib/features/onboarding/presentation/intro_screen.dart` ("Nerede ne var" metni gerekiyorsa), arb dosyaları
- Oluştur: `lib/features/backup/presentation/transfer_section.dart`
- Test: `test/features/settings/settings_test.dart`

**Arayüzler:** Bölüm başlıkları ve sırası tasarım belgesinin "Ayarlar düzeni" tablosundaki gibi. Yeni anahtarlar: `settingsGroupLock` "Kilit" / "Lock", `settingsGroupPrivacy` "Gizlilik" / "Privacy", `settingsGroupTransfer` "İçe ve dışa aktar" / "Import and export"; değişenler: `settingsGroupBackup` "Yedek" / "Backup", `settingsGroupSync` "Senkron" / "Sync". `settingsGroupSecurity` kullanılmıyorsa silinir.
- [ ] **Adım 1: Başarısız test:** ekrandaki bölüm başlıklarının sırası Android'de `[Kilit, Gizlilik, Otomatik doldurma, Yedek, Senkron, İçe ve dışa aktar, Görünüm, Hakkında]`, Windows'ta otomatik doldurma yok; her satır kendi bölümünün altında (ör. "Arka planda kilitlenme" `Kilit` altında, "Gizli olmayan kutularda normal klavye" `Gizlilik` altında, "Dışa aktar" `İçe ve dışa aktar` altında); satır sayısı eskisiyle aynı.
- [ ] **Adım 2–4:** düşer, yaz, geçer; erişilebilirlik testi (`test/accessibility`) geçer.
- [ ] **Adım 5:** Commit `özellik(ayarlar): bölümler daha anlaşılır başlıklarla`.

### Task 11: Belgeler ve sürüm

**Dosyalar:** `resources/docs/guvenlik-tasarimi.md` (alt anahtar tablosu `keykey/v1/sync-stop`; Depolama'daki cihaz sırları listesine `senkron-acildi`, `senkron-durdu`; Senkron bölümüne dur notları, tazelik, uzaktan silme; bilinen sınırlar), `resources/docs/senkron.md` (listeleme, Kaldır, kapatma), `resources/docs/google-drive.md` (sorgu `name contains 'keykey-'`, kapatma penceresi), `resources/docs/kullanim.md` (senkron ve ayarlar bölümleri), `resources/docs/senkron-durdurma.md` (yarıda kalan silme paragrafı: tek işlem olduğu için bayrak yalnızca bilgi içindir), `resources/CHANGELOG.md` ("Yayımlanmamış"), `pubspec.yaml` (`1.17.0+25`), `fastlane/metadata/android/{tr-TR,en-US}/changelogs/25.txt`, `resources/yol-haritasi.md` (Faz 5 kutuları; "bitti" ölçütünde "eski not geri konunca hiçbir cihazın kasası silinmiyor, hedeflenen cihaz durmuyor").
- [ ] **Adım 1:** Belgeleri yaz; `terms_docs_test`, `offline_claims_test` ve sürüm notu betiği (`bash resources/scripts/surum-notu.sh 1.17.0 resources/CHANGELOG.md`, yayından önce başlık 1.17.0 olunca) geçer.
- [ ] **Adım 2:** Commit `belge(senkron): durdurma, uzaktan silme ve ayarlar; 1.17.0`.

### Task 12: Son doğrulama ve yayın

- [ ] Bütün kontroller (`CLAUDE.md`, "Kontroller"), emülatörde uçtan uca testler (Android 17 ve 11), Windows derlemesi.
- [ ] Taze bir alt ajanla (opus, yüksek) dalın son incelemesi; bulgular düzeltilir.
- [ ] Proje sahibiyle telefon ↔ Windows Drive denemesi: Kaldır (koru), Kaldır (sil), Bütün cihazlarda kapat (koru); her birinden sonra yeniden açma.
- [ ] CHANGELOG başlığı `1.17.0`, etiket `v1.17.0`, yayın; PR `Faz 5: Senkronu durdurma ve ayarlar` (`Closes #20`), birleştirme, faz sonu temizliği.
