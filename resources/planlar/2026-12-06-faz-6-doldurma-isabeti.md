# Faz 6: Otomatik doldurma isabeti — uygulama planı

> **Ajanlar için:** Bu plan görev görev uygulanır (superpowers:executing-plans, ana oturumda). Adımlar `- [ ]` kutularıyla izlenir.

**Amaç:** "KeyKey ile doldur" önerisi mesaj, yorum, yanıt ve arama kutularında hiç çıkmasın; yanlış yerde çıkarsa kullanıcı onu o uygulama için kapatabilsin.

**Mimari:** Sınıflandırma Kotlin'de, JVM testleriyle sınanan saf kodda (`FieldClassifier`, `FormParser`) sıkılaşır: serbest metin kutuları (çok satır, mesaj türü, zengin içerik) hiçbir şey sayılmaz; her tahmin güçlü ya da zayıf kanıt taşır ve zayıf kimlik bilgisi tahmini ancak aynı çerçevede güçlü parola kutusu varken kalır; sözcükler kelime başından aranır ve olumsuz sözcükler sözcük tahminini kapatır. Engel listesi uygulamanın kendi `SharedPreferences` dosyasında paket adı ve etiketle durur; servis kasaya dokunmadan okur. Engel üç yerden yönetilir: klavye şeridindeki öneriye uzun basınca açılan yerel pencere, doldurma penceresindeki bağlantı, Ayarlar'daki liste.

**Teknoloji:** Kotlin (Android autofill), Flutter, Riverpod, go_router, pigeon 30.

**Tasarım:** [`resources/docs/doldurma-isabeti.md`](../docs/doldurma-isabeti.md). Plan ondan türer; ikisi birlikte okunur.

## Genel kurallar

- Sürüm `1.18.0+26` (Görev 8'de). CHANGELOG'daki "Yayımlanmamış" bölümüne eklenir.
- Servis kasaya hiç dokunmaz. Engel listesi kasanın, yedeğin ve senkronun dışında.
- minSdk 30; `ViewNode.getReceiveContentMimeTypes()` yalnızca API 31+'da okunur.
- Metinler Türkçe ve İngilizce (`lib/l10n/app_tr.arb`, `app_en.arb`; yerel pencere için `android/app/src/main/res/values/strings.xml`, `values-tr/strings.xml`). Kod adları İngilizce, yorumlar Türkçe.
- Köprü `dart run pigeon --input pigeons/platform_api.dart` ve ardından `dart format lib/core/platform/platform_api.g.dart` ile üretilir. Windows bu API'leri uygulamıyor; yalnızca üretilen C++ değişir.
- Her görevin sonunda: `dart format --output=none --set-exit-if-changed lib test integration_test`, `flutter analyze lib test`, ilgili testler; Kotlin değiştiyse `cd android && ./gradlew.bat :app:testDebugUnitTest`. Commit biçimi `<tür>(<alan>): <açıklama>`, `Refs #25`; gitleaks staged taraması.

## İnceleme odağı

1. **Gerçek giriş formları öneri almaya devam etmeli:** parola kutusu olan her form (yerel uygulama, Chrome), e-posta türlü ya da kimliğinde `username`/`email` geçen tek kutu. Test: Görev 2, mevcut bütün `FieldClassifierTest` ve `CredentialFrameTest` testleri değişmeden geçer; "güçlü tek kullanıcı adı kalıyor".
2. **Olumsuz sözcük gerçek parola kutusunu öldürmemeli:** parola türündeki kutunun ipucunda "not", "mesaj" geçse de parola sayılır. Test: Görev 2, "olumsuz sözcük parola türünü ezmiyor".
3. **Kart formu:** serbest metin kapısı kart kutularına da uygulanır ama çok satırlı olmayan kart kutuları (bugünkü bütün testler) ödeme formu kalır. Test: Görev 1, mevcut kart testleri geçer; "çok satırlı kutu kart sayılmıyor".
4. **Engellenen uygulamada kaydetme de kapanır, öteki uygulamalar etkilenmez:** Test: Görev 3, `AutofillBlocklistTest` (engelli/engelsiz paket, kaldırma).
5. **Uzun basma penceresi başka bir paketi engelleyemez:** pencere dışa kapalı (`exported=false`), paket adı yalnızca KeyKey'in kendi PendingIntent'inden gelir; her paket için ayrı PendingIntent (veri URI'si), eski paketin niyeti yeniden kullanılmaz. Test: Görev 4, emülatörde iki farklı uygulamada uzun basma doğru adı gösterir.

---

### Task 1: Serbest metin kutuları hiçbir şey sayılmaz

**Files:**
- Modify: `android/app/src/main/kotlin/io/github/aaudraa/keykey/autofill/FieldClassifier.kt` (`FieldInfo`, `FieldClassifier`, `FormParser.parse`)
- Modify: `android/app/src/main/kotlin/io/github/aaudraa/keykey/autofill/StructureParser.kt`
- Test: `android/app/src/test/kotlin/io/github/aaudraa/keykey/autofill/FieldClassifierTest.kt`

**Interfaces:**
- Produces: `FieldInfo.acceptsRichContent: Boolean = false`; `FieldClassifier.isFreeText(field: FieldInfo): Boolean`.

- [ ] **Step 1: Failing tests** (tanıdaki gerçek alanlar):

```kotlin
@Test
fun tikTokMesajKutusuKullanıcıAdıDeğil() {
    // 2026-12-06, telefonda tanı: çok satırlı, ipucunda karşı tarafın adı.
    val field = FieldInfo(inputType = 0x24001, hint = "flying v enjoyer adlı kullanıcıya mesaj gönder...")
    assertNull(kind(field))
    assertFalse(FormParser.parse(listOf(field)).hasCredentials)
}

@Test
fun serbestMetinKutularıHiçbirŞeySayılmıyor() {
    assertNull(kind(FieldInfo(inputType = 0x2c001, idEntry = "reply_bar_edittext", hint = "user'e yanıt ver")))
    assertNull(kind(FieldInfo(inputType = 0x1 or 0x40, hint = "E-posta")))          // kısa mesaj türü
    assertNull(kind(FieldInfo(inputType = 0x1 or 0x50, idEntry = "username")))      // uzun mesaj türü
    assertNull(kind(FieldInfo(inputType = 0x1 or 0x30, hint = "Konu")))             // e-posta konusu
    assertNull(kind(FieldInfo(inputType = 0x1 or 0x70, hint = "Kullanıcı adresi"))) // posta adresi
    assertNull(kind(FieldInfo(inputType = 0xb1, hint = "Kullanıcı ara")))           // süzgeç
    assertNull(kind(FieldInfo(inputType = 0x1 or 0x40000, idEntry = "login")))      // IME çok satır
    assertNull(kind(FieldInfo(inputType = 0x1, idEntry = "username", acceptsRichContent = true)))
    // Geliştirici ipucu da ezilir: yanlış ipucu veren uygulamalar var.
    assertNull(kind(FieldInfo(inputType = 0x24001, autofillHints = listOf("username"))))
}

@Test
fun çokSatırlıKutuKartSayılmıyor() {
    val form = FormParser.parse(
        listOf(
            FieldInfo(inputType = 0x24001, hint = "Kart numaranı yaz"),
            FieldInfo(inputType = 0x24001, hint = "AA/YY"),
        ),
    )
    assertFalse(form.hasCard)
}

@Test
fun parolaÖncesiTahminSerbestMetniAlmıyor() {
    val form = FormParser.parse(
        listOf(
            FieldInfo(inputType = 0x24001, idEntry = "note"),
            FieldInfo(inputType = 0x1 or 0x80),
        ),
    )
    assertEquals(emptyList<Int>(), form.of(FieldKind.USERNAME))
}
```

- [ ] **Step 2:** `cd android && ./gradlew.bat :app:testDebugUnitTest --tests "*FieldClassifierTest*"` → yeni testler FAIL (`acceptsRichContent` yok).
- [ ] **Step 3:** `FieldInfo`'ya `acceptsRichContent` ekle. `isFreeText`: `TYPE_CLASS_TEXT` ise bayraklarda `0x20000` (MULTI_LINE) ya da `0x40000` (IME_MULTI_LINE), ya da türde `0x30` (EMAIL_SUBJECT), `0x40` (SHORT_MESSAGE), `0x50` (LONG_MESSAGE), `0x70` (POSTAL_ADDRESS), `0xb0` (FILTER); ya da `acceptsRichContent`. HTML alanları (`htmlTag != null`) bu kapıdan geçmez, onları etiket ve `type` belirler. `classify` görünürlük kapılarından hemen sonra, ipuçlarından önce `isFreeText` ise `null` döner; `isPlainText` serbest metinde `false`; `FormParser.parse` serbest metin alanının kart tahminini de `null` yapar. `StructureParser`: API 31+'da `node.receiveContentMimeTypes` boş değilse `acceptsRichContent = true`.
- [ ] **Step 4:** Aynı komut → bütün `FieldClassifierTest`, `CardClassifierTest`, `CredentialFrameTest`, `CardFillTest` PASS.
- [ ] **Step 5:** Commit `düzeltme(otomatik-doldurma): mesaj ve yorum kutuları giriş kutusu sayılmıyor`.

### Task 2: Güçlü ve zayıf kanıt, kelime başı, olumsuz sözcükler

**Files:**
- Modify: `android/app/src/main/kotlin/io/github/aaudraa/keykey/autofill/FieldClassifier.kt`
- Test: `android/app/src/test/kotlin/io/github/aaudraa/keykey/autofill/FieldClassifierTest.kt`

**Interfaces:**
- Consumes: `FieldClassifier.isFreeText` (Task 1).
- Produces: `data class FieldGuess(val kind: FieldKind, val strong: Boolean)`; `FieldClassifier.guess(field: FieldInfo): FieldGuess?`; `classify(field) = guess(field)?.kind` (imza aynı kalır).

- [ ] **Step 1: Failing tests:**

```kotlin
private fun guess(field: FieldInfo) = FieldClassifier.guess(field)

@Test
fun kanıtınGücü() {
    assertEquals(FieldGuess(FieldKind.USERNAME, true), guess(FieldInfo(autofillHints = listOf("username"))))
    assertEquals(FieldGuess(FieldKind.USERNAME, true), guess(FieldInfo(inputType = textEmail)))
    assertEquals(FieldGuess(FieldKind.USERNAME, true), guess(FieldInfo(inputType = text, idEntry = "et_user_name")))
    assertEquals(FieldGuess(FieldKind.USERNAME, true), guess(html("type" to "text", "name" to "login")))
    assertEquals(FieldGuess(FieldKind.PASSWORD, true), guess(FieldInfo(inputType = textPassword)))
    assertEquals(FieldGuess(FieldKind.USERNAME, false), guess(FieldInfo(inputType = text, hint = "Kullanıcı adı")))
    assertEquals(FieldGuess(FieldKind.USERNAME, false), guess(html("type" to "text", "placeholder" to "E-posta")))
    assertEquals(FieldGuess(FieldKind.PASSWORD, false), guess(FieldInfo(inputType = text, hint = "Şifre")))
    // Anlamı belirsiz sözcük kimlikte de zayıf.
    assertEquals(FieldGuess(FieldKind.USERNAME, false), guess(FieldInfo(inputType = text, idEntry = "account_number")))
    assertEquals(FieldGuess(FieldKind.USERNAME, false), guess(FieldInfo(inputType = text, idEntry = "musteri_no")))
}

@Test
fun sözcüklerKelimeBaşındanAranıyor() {
    assertEquals(FieldKind.PASSWORD, kind(FieldInfo(inputType = text, hint = "Şifreniz")))
    assertEquals(FieldKind.USERNAME, kind(FieldInfo(inputType = text, idEntry = "loginEmail")))
    assertEquals(FieldKind.USERNAME, kind(FieldInfo(inputType = text, idEntry = "user_name")))
    // "hesap" "hesaplama"nın başı ama "hesapla" olumsuz sözcük.
    assertNull(kind(FieldInfo(inputType = text, hint = "Kredi hesaplama")))
    // Kelimenin ortasındaki parça tutmaz.
    assertNull(kind(FieldInfo(inputType = text, idEntry = "superuserx")))
}

@Test
fun olumsuzSözcüklerSözcükTahmininiKapatıyor() {
    assertNull(kind(FieldInfo(inputType = text, hint = "Kullanıcıya mesaj gönder")))
    assertNull(kind(FieldInfo(inputType = text, idEntry = "comment_user_input")))
    assertNull(kind(FieldInfo(inputType = text, hint = "Hesap numarası veya IBAN")))
    assertNull(kind(FieldInfo(inputType = text, idEntry = "user_bio")))
    assertNull(kind(FieldInfo(inputType = text, hint = "Kullanıcı ara")))
}

@Test
fun olumsuzSözcükParolaTürünüEzmiyor() {
    assertEquals(FieldKind.PASSWORD, kind(FieldInfo(inputType = textPassword, hint = "Şifre (not: en az 8 karakter)")))
    assertEquals(FieldKind.USERNAME, kind(FieldInfo(inputType = textEmail, hint = "Mesajlar için e-posta")))
}

@Test
fun zayıfKimlikBilgisiParolaKutusuOlmadanKalmıyor() {
    // Instagram hikâye yanıtı: tek satır, ipucunda karşı tarafın adı.
    val story = FormParser.parse(listOf(FieldInfo(inputType = 0xc001, idEntry = "reply_message", hint = "mailci_user'e mesaj gönder…")))
    assertFalse(story.hasCredentials)
    val lone = FormParser.parse(listOf(FieldInfo(inputType = text, hint = "Kullanıcı adı")))
    assertFalse(lone.hasCredentials)
    val transfer = FormParser.parse(listOf(FieldInfo(inputType = text, idEntry = "account_number")))
    assertFalse(transfer.hasCredentials)
}

@Test
fun güçlüTekKullanıcıAdıKalıyor() {
    assertEquals(listOf(0), FormParser.parse(listOf(FieldInfo(inputType = textEmail))).of(FieldKind.USERNAME))
    assertEquals(listOf(0), FormParser.parse(listOf(FieldInfo(inputType = text, idEntry = "username"))).of(FieldKind.USERNAME))
    assertEquals(listOf(0), FormParser.parse(listOf(html("type" to "text", "autocomplete" to "username"))).of(FieldKind.USERNAME))
}

@Test
fun zayıfKutularGüçlüParolanınYanındaKalıyor() {
    val form = FormParser.parse(
        listOf(
            FieldInfo(inputType = text, hint = "Müşteri numarası"),
            FieldInfo(inputType = numberPassword, hint = "Şifre"),
        ),
    )
    assertEquals(listOf(0), form.of(FieldKind.USERNAME))
    assertEquals(listOf(1), form.of(FieldKind.PASSWORD))
}

@Test
fun parolaBaşkaÇerçevedeyseZayıfKullanıcıAdıKalmıyor() {
    val form = FormParser.parse(
        listOf(
            FieldInfo(inputType = text, hint = "Kullanıcı adı", frameDomain = "reklam.example"),
            FieldInfo(inputType = textPassword, frameDomain = "giris.example"),
        ),
    )
    assertEquals(emptyList<Int>(), form.of(FieldKind.USERNAME))
}
```

Ayrıca `olumsuzSözcükParolaTürünüEzmiyor`'a: `assertEquals(FieldKind.USERNAME, kind(FieldInfo(inputType = text, hint = "E-posta adresi")))` (adres olumsuz sözcük değil; posta adresini giriş türü yakalar).

- [ ] **Step 2:** Test komutu → FAIL (`FieldGuess` yok).
- [ ] **Step 3:** Uygula:
  - `tokens(text)`: büyük harf geçişlerinde (`aB`) böl, `normalize`daki İ/I kuralıyla küçült, `[^\p{L}\p{N}]+` ile böl. Aday dizgiler: her kelime ve yan yana 2 ve 3 kelimenin birleşimi. Sözcük (ayırıcıları atılmış hali, ör. `e-posta` → `eposta`, `doğrulama kodu` → `doğrulamakodu`) bir adayın başıysa tutar. Üç harfli ve daha kısa olumsuz sözcükler (`not`, `ara`, `bio`) yalnızca tam kelimeyle tutar.
  - Kaynak ayrımı: kimlik metni = `idEntry`, HTML `name`, `id`; görünen metin = `hint`, HTML `placeholder`.
  - Sıra: kapılar → serbest metin (Task 1) → ipuçları (güçlü) → HTML `type` kapıları, `autocomplete` (güçlü) → `IGNORED_WORDS` (search, captcha, arama) → OTP sözcükleri (OTP; gücü önemsiz, `strong = false`) → parola türü (güçlü; yeni parola sözcükleri iki metinde de aranır) → **olumsuz sözcükler** (iki metinde de; varsa `null`) → parola sözcükleri → e-posta türü (güçlü) → kullanıcı adı sözcükleri. Sözcük tahmini kimlik metninde tuttuysa güçlü, yalnızca görünen metinde tuttuysa zayıf; `AMBIGUOUS_USERNAME_WORDS` = hesap, account, müşteri, musteri, customer her zaman zayıf.
  - `NEGATIVE_WORDS` = mesaj, message, yorum, comment, yanıt, yanit, reply, cevap, açıklama, aciklama, caption, bio, not, note, ara, kupon, coupon, promo, iban, tutar, amount, hesapla, konu, subject, sohbet, chat. ("adres" ve "address" yok: "E-posta adresi" kullanıcı adıdır.)
  - `FormParser.parse`: `logins = fields.map { FieldClassifier.guess(it) }`. Türler çıkarıldıktan sonra, kullanıcı adı tahmininden **önce**: güçlü PASSWORD/NEW_PASSWORD bulunan çerçeveler kümesi (çerçeve = `frameDomain` küçük harf, `null` dahil); zayıf USERNAME/PASSWORD/NEW_PASSWORD'u, çerçevesi bu kümede değilse `null` yap. "Parolanın önündeki metin kutusu" tahmini yalnızca kalan parola kutularına bakar (bugünkü kod).
- [ ] **Step 4:** Test komutu → bütün autofill JVM testleri PASS (mevcut testler değişmeden).
- [ ] **Step 5:** Commit `düzeltme(otomatik-doldurma): görünen yazıdaki sözcük tek başına giriş kutusu yapmıyor`.

### Task 3: Engel listesi ve servis

**Files:**
- Create: `android/app/src/main/kotlin/io/github/aaudraa/keykey/autofill/AutofillBlocklist.kt`
- Modify: `android/app/src/main/kotlin/io/github/aaudraa/keykey/autofill/KeyKeyAutofillService.kt`
- Test: `android/app/src/test/kotlin/io/github/aaudraa/keykey/autofill/AutofillBlocklistTest.kt`

**Interfaces:**
- Produces:
  - `interface KeyValueStore { fun getString(key: String): String?; fun putString(key: String, value: String?) }` ve `SharedPreferencesStore(context)` (dosya adı `otomatik-doldurma-engel`, `MODE_PRIVATE`).
  - `class AutofillBlocklist(private val store: KeyValueStore)`: `fun isBlocked(packageName: String): Boolean`, `fun block(packageName: String, label: String?)`, `fun unblock(packageName: String)`, `fun all(): List<BlockedApp>` (etikete göre sıralı; `BlockedApp` pigeon sınıfı Task 5'te, burada `data class BlockedEntry(val packageName: String, val label: String?)`). Saklama tek anahtar `engel` altında JSON dizisi `[{"p":"…","l":"…"}]`; bozuk JSON boş liste sayılır.
  - `AutofillBlocklist.of(context: Context): AutofillBlocklist`.

- [ ] **Step 1: Failing test** (bellekteki `KeyValueStore` sahtesiyle): `engellenenPaketBilinir`, `kaldırınca öneri geri gelir`, `ikinci engel etiketi günceller ve tekrarlamaz`, `bozukKayıtBoşListe`, `listeEtiketeGöreSıralı` (etiketi olmayan paket adıyla sıralanır).
- [ ] **Step 2:** `./gradlew.bat :app:testDebugUnitTest --tests "*AutofillBlocklistTest*"` → FAIL.
- [ ] **Step 3:** Uygula. Serviste `onFillRequest` ve `onSaveRequest`, `IgnoredPackages` denetiminin yanında `AutofillBlocklist.of(this).isBlocked(parsed.packageName)` ise `callback.onSuccess(null)` / `callback.onSuccess()`.
- [ ] **Step 4:** Test komutu → PASS.
- [ ] **Step 5:** Commit `özellik(otomatik-doldurma): önerilmeyen uygulamalar listesi`.

### Task 4: Öneriye uzun basınca "Bu uygulamada önerme"

**Files:**
- Create: `android/app/src/main/kotlin/io/github/aaudraa/keykey/autofill/AutofillBlockActivity.kt`
- Modify: `KeyKeyAutofillService.kt` (`inlinePresentation`), `AndroidManifest.xml`, `res/values/strings.xml`, `res/values-tr/strings.xml`

**Interfaces:**
- Consumes: `AutofillBlocklist` (Task 3).
- Produces: `AutofillBlockActivity.intent(context: Context, packageName: String): Intent` — veri `Uri.fromParts("keykey-engel", packageName, null)`.

- [ ] **Step 1:** `inlinePresentation(spec, label, packageName)`: attribution PendingIntent `AutofillBlockActivity.intent(this, packageName)`, `FLAG_IMMUTABLE`, istek kodu 0; veri URI'si paketler arasında ayrı PendingIntent sağlar.
- [ ] **Step 2:** `AutofillBlockActivity` (`android.app.Activity`, arayüzsüz; `onCreate`'te `android.app.AlertDialog`, `Theme.DeviceDefault.Dialog.Alert` temasıyla): başlık `autofill_block_title` ("%1$s için doldurma önerilmesin mi?"), metin `autofill_block_message` ("KeyKey bu uygulamada ne doldurmayı ne kaydetmeyi önerir. Ayarlar > Otomatik doldurma > Önerilmeyen uygulamalar'dan geri açabilirsin."), düğmeler `autofill_block_confirm` ("Önerme") ve `android.R.string.cancel`. Etiket `packageManager.getApplicationLabel`, okunamazsa paket adı. Onayda `AutofillBlocklist.of(this).block(pkg, label)`, `Toast` `autofill_blocked_toast` ("%1$s için öneriler kapatıldı"), `finish()`. Pencere kapanınca da `finish()`. Paket adı KeyKey'in kendisiyse ya da boşsa hemen `finish()`. İngilizce metinler `values/`, Türkçeler `values-tr/`.
- [ ] **Step 3:** Manifest: `exported="false"`, `excludeFromRecents="true"`, `noHistory="true"`, `taskAffinity=""`, tema saydam (`@android:style/Theme.Translucent.NoTitleBar`).
- [ ] **Step 4:** `./gradlew.bat :app:assembleDebug` derleniyor; emülatörde (Görev 9) uzun basma denenir.
- [ ] **Step 5:** Commit `özellik(otomatik-doldurma): öneriye uzun basınca bu uygulamada önermeme`.

### Task 5: Köprü: engel listesi Dart'ta

**Files:**
- Modify: `pigeons/platform_api.dart`, üretilen `lib/core/platform/platform_api.g.dart`, `PlatformApi.g.kt`, `windows/runner/platform_api.g.{h,cpp}`
- Modify: `AutofillSetup.kt`, `AutofillActivity.kt`
- Modify: `lib/features/autofill/application/autofill_setup.dart`, `lib/features/autofill/application/autofill_bridge.dart`
- Modify: `test/support/fake_vault_service.dart` (`FakeAutofillSetup`) ve `AutofillBridge` sahtesi (hangi dosyadaysa)

**Interfaces:**
- Produces (pigeon):
  - `class BlockedApp { String packageName; String? label; }`
  - `AutofillSetupApi`: `List<BlockedApp> blockedApps();`, `void unblockApp(String packageName);`
  - `AutofillApi`: `void blockCurrentApp(String notice);` — isteğin paketini (ve etiketini) listeye ekler, `notice` bildirimini gösterir, hiçbir şey doldurmadan kapanır. İstek yoksa yalnızca kapanır.
- Produces (Dart):
  - `AutofillSetupBridge`: `Future<List<BlockedApp>> blockedApps()`, `Future<void> unblockApp(String packageName)` (`BlockedApp` Dart'ta `platform_api.g.dart`'tan dışa açılır).
  - `AutofillBridge`: `Future<void> blockCurrentApp({required String notice})`.
  - `FakeAutofillSetup.blocked` (`List<BlockedApp>`), `FakeAutofillBridge.blocked` (`bool`).

- [ ] **Step 1:** Pigeon tanımları; üret ve biçimle.
- [ ] **Step 2:** Kotlin: `AutofillSetup.blockedApps()` `AutofillBlocklist.of(activity).all()` → `BlockedApp`; `unblockApp`. `AutofillActivity.blockCurrentApp(notice)`: `parsed?.packageName` varsa `block(pkg, request?.appLabel)`, `Toast`, `cancel()`.
- [ ] **Step 3:** Dart köprüleri ve sahteler.
- [ ] **Step 4:** `flutter analyze lib test`, `flutter test test/features/autofill test/features/settings` → PASS; `./gradlew.bat :app:assembleDebug` derleniyor.
- [ ] **Step 5:** Commit `özellik(otomatik-doldurma): engel listesinin köprüsü`.

### Task 6: Doldurma penceresinde "Bu uygulamada önerme"

**Files:**
- Create: `lib/features/autofill/presentation/autofill_block_link.dart`
- Modify: `lib/features/autofill/presentation/autofill_app.dart` (kilit adımı), `autofill_pick_screen.dart`, `autofill_card_pick_screen.dart`, ARB dosyaları
- Test: `test/features/autofill/autofill_block_link_test.dart`

**Interfaces:**
- Consumes: `AutofillBridge.blockCurrentApp` (Task 5), `AutofillTarget`.
- Produces: `class AutofillBlockLink extends ConsumerWidget { const AutofillBlockLink({required this.target}); }`.

- [ ] **Step 1: Failing widget test:** bağlantı uygulamada "Bu uygulamada önerme", güvenilen tarayıcıda (`webDomain != null`) "Bu tarayıcıda önerme" yazar; dokununca onay penceresi (başlık `autofillBlockTitle(name)`, metin `autofillBlockBody` ya da tarayıcıda `autofillBlockBrowserBody`); "Önerme" → `FakeAutofillBridge.blocked == true` ve bildirim `autofillBlockedNotice(name)`; "Vazgeç" → hiçbir şey. Kaydetme ekranında bağlantı yok.
- [ ] **Step 2:** `flutter test test/features/autofill/autofill_block_link_test.dart` → FAIL.
- [ ] **Step 3:** Bileşen: küçük `TextButton`, pencerenin altında; ad `autofillTargetName(target)`, tarayıcıda uygulama etiketi. ARB anahtarları: `autofillBlockApp` ("Bu uygulamada önerme" / "Don't suggest in this app"), `autofillBlockBrowser` ("Bu tarayıcıda önerme" / "Don't suggest in this browser"), `autofillBlockTitle` ("{name} için doldurma önerilmesin mi?" / "Stop suggesting autofill in {name}?"), `autofillBlockBody` ("KeyKey bu uygulamada ne doldurmayı ne kaydetmeyi önerir. Ayarlar > Otomatik doldurma > Önerilmeyen uygulamalar'dan geri açabilirsin." / İngilizcesi), `autofillBlockBrowserBody` (aynısı, "bu tarayıcıdaki bütün sitelerde"), `autofillBlockConfirm` ("Önerme" / "Don't suggest"), `autofillBlockedNotice` ("{name} için öneriler kapatıldı" / "Suggestions turned off for {name}"). Vazgeç için projedeki mevcut iptal anahtarı kullanılır. Kilit adımında (`AutofillHome`, `VaultLocked`, kaydetme değilse) ve iki seçim ekranında gösterilir.
- [ ] **Step 4:** Test → PASS; `flutter test test/features/autofill` PASS.
- [ ] **Step 5:** Commit `özellik(otomatik-doldurma): doldurma penceresinde bu uygulamada önermeme`.

### Task 7: Ayarlar'da "Önerilmeyen uygulamalar"

**Files:**
- Create: `lib/features/autofill/presentation/autofill_blocked_apps_screen.dart`
- Modify: `lib/features/autofill/presentation/autofill_setup_section.dart`, `lib/app/router.dart` (`AppRoutes.autofillBlockedApps = '/ayarlar/onerilmeyen-uygulamalar'`), ARB dosyaları
- Test: `test/features/autofill/autofill_blocked_apps_screen_test.dart`, `test/features/settings/...` (bölüm satırı)

**Interfaces:**
- Consumes: `AutofillSetupBridge.blockedApps/unblockApp` (Task 5), `AppPackagesApi.appIcon` üzerinden mevcut simge sağlayıcısı (kayıt ekranındaki uygulama simgesi nasıl yükleniyorsa).
- Produces: `class AutofillBlockedAppsScreen extends ConsumerStatefulWidget`.

- [ ] **Step 1: Failing tests:** liste boşsa Ayarlar'da satır yok; doluysa satır "Önerilmeyen uygulamalar" ve alt yazı `settingsAutofillBlockedCount(n)` ("{n} uygulama" / "{n} apps", çoğul kuralıyla); dokununca ekran açılır; ekranda her satır simge, etiket (yoksa paket adı) ve "Yeniden öner" düğmesi; düğme `unblockApp` çağırır ve satır kaybolur; son satır gidince ekranda `autofillBlockedEmpty` ("Bütün uygulamalarda öneriliyor.") yazar.
- [ ] **Step 2:** Testler → FAIL.
- [ ] **Step 3:** Ekran ve satır. `AutofillSetupSection` listeyi durumla birlikte okur (ekran açılınca ve uygulamaya dönülünce), satırı `children`'dan önce koyar; ekrandan dönünce yeniden okur. ARB: `settingsAutofillBlocked`, `settingsAutofillBlockedCount`, `autofillBlockedTitle` ("Önerilmeyen uygulamalar"), `autofillBlockedUnblock` ("Yeniden öner" / "Suggest again"), `autofillBlockedEmpty`.
- [ ] **Step 4:** Testler → PASS; `flutter test test/features/settings test/features/autofill` PASS.
- [ ] **Step 5:** Commit `özellik(ayarlar): önerilmeyen uygulamalar listesi`.

### Task 8: Belgeler ve sürüm

**Files:**
- Modify: `resources/docs/guvenlik-tasarimi.md` (Otomatik doldurma > Akış 1. adım: serbest metin, güçlü/zayıf kanıt, engel listesi; cihazda şifresiz tutulanlar: `otomatik-doldurma-engel`), `resources/docs/kullanim.md` (otomatik doldurma: yanlış yerde öneri, "Bu uygulamada önerme", Ayarlar listesi), `resources/CHANGELOG.md` ("Yayımlanmamış" altında Yeni ve Düzeltilenler), `pubspec.yaml` (`1.18.0+26`), `resources/yol-haritasi.md`, `resources/docs/doldurma-isabeti.md` (Durum satırı)

- [ ] **Step 1:** Belgeleri yaz. CHANGELOG: Yeni → "Bu uygulamada önerme" (öneriye uzun basınca, doldurma penceresinden; Ayarlar'da liste); Düzeltilenler → "Mesaj, yorum, yanıt ve arama kutularında 'KeyKey ile doldur' önerisi artık çıkmıyor (TikTok'ta gönderinin altındaki mesaj kutusu gibi)."
- [ ] **Step 2:** Bütün kontroller: biçim, `flutter analyze lib test`, `flutter test`, `./gradlew.bat :app:testDebugUnitTest`.
- [ ] **Step 3:** Commit `belge(otomatik-doldurma): isabet kuralları ve önerilmeyen uygulamalar`.

### Task 9: Deneme, son inceleme, yayın

- [ ] **Step 1:** Emülatör (Android 17, Gboard): örnek giriş uygulamasında ve Chrome'da (127.0.0.1 üzerinden test sayfası) öneri çıkıyor; doldurma penceresindeki bağlantı; öneriye uzun basma penceresi (iki farklı uygulamada doğru ad); Ayarlar listesi, geri açma; Android 11 emülatöründe aynı akışın kısa denemesi (`receiveContentMimeTypes` yok).
- [ ] **Step 2:** Taze bir opus/high alt ajanla bütün dalın incelemesi; bulgular düzeltilir.
- [ ] **Step 3:** Proje sahibinin telefonu ("telefonu bağlar mısın"): TikTok gönderi kutusunda öneri yok; Instagram'ın ve bir bankanın girişinde öneri var; uzun basma Samsung klavyesinde çalışıyor mu; doldurma penceresinden engelleme ve Ayarlar'dan geri açma. Sürüm için GitHub taslağından kurulur (yayin.md).
- [ ] **Step 4:** PR `Faz 6: Otomatik doldurma isabeti` (`Refs #25`), CI yeşilse birleştir; faz temizliği.
- [ ] **Step 5:** Microsoft Store 1.17.0'ı onaylayınca `v1.18.0` yayını (Play kapalı test, GitHub, Microsoft Store; Store için ayrı kısa "yenilikler" metni).
