---
title: Kullanım koşulları
lang: tr
permalink: /kosullar/
other: /terms/
---

# Kullanım koşulları

**Sürüm:** 7 · **Tarih:** 2026-12-07 · English: [Terms of use](terms.md)

KeyKey bu koşulları kasa kurulmadan ya da açılmadan önce bir kez gösterir; "Okudum, anladım ve kabul ediyorum." işaretlenmeden devam edilmez. Ayarlar → Hakkında → **Kullanım koşulları**'ndan yeniden okunabilir. Uygulamadaki metinle bu sayfa aynıdır; koşullar değişirse sürüm numarası artar ve uygulama yeni metni bir kez daha sorar. Verilerle ilgili ayrıntılar [gizlilik bildiriminde](gizlilik.md), lisansın tamamı [GPL-3.0 metninde](https://www.gnu.org/licenses/gpl-3.0.html).

KeyKey'i kullanmaya başlamadan önce lütfen oku. Kısa tuttuk; her madde KeyKey'in gerçekte nasıl çalıştığını anlatıyor.

## Verilerin senin elinde

Parolaların, 2FA hesapların, kartların ve notların telefonundaki ya da bilgisayarındaki kasada durur. Yedek ya da dışa aktarma dosyası yalnızca sen istersen oluşur ve senin seçtiğin yere kaydedilir. KeyKey hesap açtırmaz, sunucusu yoktur, reklam göstermez, kullanım bilgisi toplamaz. İnternete yalnızca şunlar için çıkar: parola raporundaki sızıntı kontrolü (parolalarının kendisi gönderilmez), açarsan senkron, açarsan otomatik doldurmada uygulamanın sitesinin doğrulanması (siteye kasandan bir şey gitmez) ve Windows'ta kurulum dosyasıyla kurduysan günde bir kez güncelleme denetimi (yalnızca KeyKey'in sürümü gider, Ayarlar'dan kapatılabilir). Bir bağlantıyı açtığında sayfa tarayıcında açılır. Geliştiriciler verilerini göremez, toplamaz ve saklamaz.

## Kasa nasıl korunur

Kasa, ana parolandan Argon2id ile türetilen bir anahtarla korunur; kayıtlar XChaCha20-Poly1305 ile şifrelenir. Ana parolan hiçbir yere kaydedilmez. Parmak iziyle ya da Windows Hello ile açmayı açarsan kasanın anahtarı, cihazın güvenli donanımında (Android Keystore ya da Windows Hello'nun TPM'deki anahtarı) duran bir anahtarla korunur.

## Ana parola ve kurtarma anahtarı yalnızca sende

Ana parolanı ve kurtarma anahtarını yalnızca sen bilirsin. İkisini birden kaybedersen kasan açılamaz; geliştiriciler dahil kimse verilerini kurtaramaz. İkisini de kimseyle paylaşma: KeyKey ana parolanı hiçbir zaman e-postayla ya da mesajla sormaz.

## Yedek almak senin elinde

Telefon ya da bilgisayar kaybolur, bozulur ya da KeyKey silinirse kasa da gider. Düzenli olarak şifreli yedek almak ve yedeği güvenli bir yerde saklamak senin sorumluluğundadır. Şifresiz dışa aktarma dosyası korumasızdır; işin bitince sil.

## Senkronu açarsan

Senkronu açarsan kasanın şifreli bir kopyası senin seçtiğin yere, Google Drive'ına ya da kendi WebDAV sunucuna yazılır ve aynı yeri kullanan telefonlarınla ve bilgisayarlarınla eşitlenir. Kopya ana parolanla şifrelidir; ne Google ne de sunucu içeriğini okuyabilir. KeyKey ve geliştiricileri o yere erişmez. Google Drive'ı Google'ın kendi koşullarıyla kullanırsın; Google hesabının ve kendi sunucunun güvenliği, uygulama parolasının saklanması senin ya da sağlayıcının sorumluluğundadır. Senkron yedek yerine geçmez: bir cihazda silinen kayıt öteki cihazlardan da silinir, bu yüzden yedek almayı sürdür.

## Cihazının güvenliği

Ele geçirilmiş bir telefonda ya da bilgisayarda hiçbir uygulama verilerini koruyamaz. Cihazını güncel tut ve ekran kilidi kullan; root'lu bir telefonda ya da güvenmediğin uygulamaların yanında kullanma. Bilgisayarda aynı Windows kullanıcısıyla çalışan programlar KeyKey açıkken verilerine erişebilir. Kopyaladığın parola 30 saniye sonra panodan silinir; o süre içinde panoya erişebilen uygulamalar onu okuyabilir, bazı klavyelerin pano geçmişi onu daha uzun tutabilir.

## Açık kaynak, bağımsız denetimden geçmedi

KeyKey ücretsiz ve açık kaynaklıdır (GPL-3.0); kodunu herkes inceleyebilir. Kodun büyük kısmı bir yapay zekâ asistanıyla yazıldı. KeyKey henüz bağımsız bir güvenlik denetiminden geçmedi.

## Garanti yoktur

KeyKey olduğu gibi, hiçbir garanti olmadan sunulur. Yürürlükteki hukukun izin verdiği ölçüde geliştiriciler; veri kaybından, verilerinin başkalarının eline geçmesinden ya da KeyKey'in kullanımından doğan zararlardan sorumlu tutulamaz. Ayrıntılar GPL-3.0 lisansının 15. ve 16. maddelerinde (Ayarlar → Hakkında → Lisanslar).
