# Kutuyu göremeyince ikinci basış — uygulama planı

> **Ajanlar için:** superpowers:executing-plans ile görev görev uygulanır. Adımlar `- [ ]` ile izlenir.

**Amaç:** Hedefte odaklı kutu görünmüyorsa KeyKey körlemesine yazmaz; seçim bekletilir, kullanıcı kutuya tıklayıp kısayola yeniden basınca yazılır.

**Mimari:** C++ kısayol anında odağın bilinip bilinmediğini (`focusKnown`) Pigeon ile Dart'a verir. Dart'taki `QuickFillController` yeni bir `QuickFillArmed` durumuyla bekleyen seçimi tutar; ikinci kısayolda aynı hedefse doğrudan `type` çağırır.

**Teknoloji:** C++ (UI Automation), Pigeon 30, Flutter/Riverpod.

**Tasarım:** [`docs/masaustu-doldurma.md`](../docs/masaustu-doldurma.md), "Kutuyu göremeyince: ikinci basış".

## Genel kısıtlar

- Bekleyen seçim en çok 1 dakika (`armedTimeout = Duration(minutes: 1)`).
- Program adı (tarayıcıda `choiceKey`) farklıysa bekleyen seçim atılır, asla yazılmaz.
- Esc, kilit, süre dolması bekleyen seçimi siler.
- Köprü: `dart run pigeon --input pigeons/platform_api.dart` ardından `dart format lib/core/platform/platform_api.g.dart`.
- Metinler Türkçe; kod adları İngilizce.

## Gözden geçirmede bakılacaklar

- Bekleyen seçim varken odak kaybı (kullanıcının tıklaması) bekleyen seçimi silmemeli, yalnızca pencereyi kapatmalı.
- Bekleyen seçim varken kasa kilitlenirse ikinci basış yazmamalı, seçim penceresini açmalı.
- İkinci basışta yazma başarısızsa hata penceresi açılmalı (`QuickFillFailed`).
- Süre dolduktan sonraki kısayol normal seçim penceresini açmalı.
- Tarayıcıda aynı program ama farklı site: bekleyen seçim atılmalı.

---

### Görev 1: C++ `focusKnown`

**Dosyalar:** `pigeons/platform_api.dart` (`QuickFillTargetInfo`), üretilen köprüler, `windows/runner/focus_restorer.{h,cpp}`, `windows/runner/desktop_api.cpp` (`OnHotkey`), `lib/features/autofill/domain/quick_fill_target.dart`, `lib/core/platform/desktop_bridge.dart`, `resources/scripts/yazma-deneme-penceresi.ps1`, `integration_test/quick_fill_test.dart`.

**Arayüz:** `QuickFillTargetInfo({required String exeName, required String title, required bool focusKnown})`; `QuickFillTarget.focusKnown` (bool, varsayılan `true`); `bool FocusRestorer::Capture(DWORD)` odak biliniyorsa `true` döner.

- [ ] Windows testi: deneme penceresi `-Kutusuz` (kutusuz boş form) ile açılınca `hit.focusKnown` `false`; ilk testte (kutulu) `true`.
- [ ] Kırmızı olduğunu gör.
- [ ] Uygula: biliniyor = belirli öğe; ya da Document ve `FrameworkId` "Chrome"/"Gecko" değil.
- [ ] Yeşil; commit.

### Görev 2: Dart bekleyen seçim

**Dosyalar:** `lib/features/autofill/application/quick_fill_controller.dart`, `lib/features/autofill/presentation/quick_fill_overlay.dart`, `lib/l10n/app_*.arb`, `test/features/autofill/application/quick_fill_controller_test.dart`.

**Arayüz:** `final class QuickFillArmed extends QuickFillState { QuickFillArmed(QuickFillTarget target, LoginItem item, QuickFillAction action, String otpCode) }`; `fill` hedef `focusKnown == false` ise `QuickFillArmed`'e geçer, yazmaz.

- [ ] Birim testleri: (1) `focusKnown: false` doldurma yazmaz, durum `QuickFillArmed`; (2) odak kaybı durumu korur, `exitQuickFill` çağrılır; (3) aynı programda ikinci kısayol `enterQuickFill` çağırmadan yazar, durum `QuickFillIdle`; (4) başka programda ikinci kısayol yazmaz, `QuickFillActive(yeni hedef)`; (5) 1 dakika sonra kısayol seçim penceresini açar (`fakeAsync`); (6) kilit bekleyen seçimi siler; (7) ikinci basışta hata `QuickFillFailed` ve `enterQuickFill`.
- [ ] Kırmızı.
- [ ] Uygula; pencerede `quickFillArmed` metni: "KeyKey bu pencerede giriş kutusunu göremiyor. Kutuya tıkla, sonra {shortcut} kısayoluna yeniden bas. Seçimin 1 dakika bekler." ve "Kapat" düğmesi.
- [ ] Yeşil, `flutter analyze`, biçim; commit.

### Görev 3: Belge, deneme, kurucu

- [ ] Güvenlik tasarımına bekleyen seçimin bellekte 1 dakika durduğunu ekle.
- [ ] Bütün kontroller; Windows testleri; kurucu yeniden üretilir; commit ve push.
