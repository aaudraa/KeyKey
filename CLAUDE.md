# KeyKey için Claude Code kuralları

KeyKey, Android için hesapsız, sunucusuz ve açık kaynak bir parola yöneticisi ve 2FA uygulaması (Flutter). Android sürümü yalnızca Google Play'de, Windows sürümü Microsoft Store'da (ve GitHub yayınında kurucu olarak) dağıtılır.

Bu dosya yalnızca kuralları içerir. Durum, plan ve kararların tek kaynağı [`resources/yol-haritasi.md`](resources/yol-haritasi.md), işe başlamadan onu oku. Kripto işlerinde kod [`resources/docs/guvenlik-tasarimi.md`](resources/docs/guvenlik-tasarimi.md) ile çelişemez.

## Çalışma

- Küçük adımlarla ilerle ve commit'leri push'la. Yeni faza kullanıcı onay vermeden başlama.
- Her faz tek dalda yürür: `faz/<numara>-<kısa-ad>`. Biten dallar silinmez.
- Eksik bir araç varsa etrafından dolaşma, kur.
- Issue ve milestone'ları iş ilerledikçe güncel tut.

## Faz sonu temizliği

Bir faz, temizlik yapılıp kullanıcıya raporlanmadan bitmiş sayılmaz; sonraki faza geçilmez.

- Actions: başarısız koşuların nedenine bak, düzeldiyse başarısız, iptal ve atlanmış koşu kayıtlarını sil. Uyarıları gözden geçir.
- Önbellek: birleşmiş PR'ların kayıtlarını sil, `main`'de her anahtar ailesinin yalnızca en yenisini bırak.
- Artifact'leri sil; kalıcı dosyalar yayınlarda durur.
- Açık issue, PR, milestone, taslak yayın ve güvenlik uyarılarına bak.
- Birleşmiş Dependabot dallarını sil (`faz/` ve `bakim/` dalları kalır).
- Yerelde `flutter clean` çalıştır.

## Birleştirme

- `main`'e PR, fazın kodu bitip denenince açılır. Mağaza adımları (Play'in herkese açılması gibi) PR'ı bekletmez; faz issue'su o adımlar bitene kadar açık kalır, PR onu `Closes` ile kapatmaz.
- Kullanıcı PR'ları önceden onayladı: CI ve kontroller yeşilse PR ayrıca sorulmadan birleştirilir. Kullanıcıya verilen raporda hangi PR'ların birleştiği yazılır.
- GitHub'daki "Keep my email addresses private" ayarı proje boyunca açık; birleştirmeden önce yeniden sorma.
- Yalnızca şu komutla birleştir, başarısız olursa düz birleştirmeye dönme: `gh pr merge --merge --author-email 184309740+aaudraa@users.noreply.github.com`

## Depo düzeni

- Proje kodu olmayan her dosya `resources/` altına girer. Kökte yalnızca orada olmak zorunda olanlar kalır.
- Commit, issue, PR, belge ve kod yorumları Türkçedir. Kod adları İngilizce kalır. `Closes #n` da İngilizce kalmalı.
- Commit biçimi: `<tür>(<alan>): <kısa açıklama>`. Türler yol haritasının "Commit mesajları" bölümünde.

## Kontroller

```sh
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter test integration_test -d <cihaz>
```
