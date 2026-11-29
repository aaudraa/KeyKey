# Uygulama içeriği formları

Play Console → Politika ve programlar → **Uygulama içeriği**. Bunların hepsi ilk yayından önce doldurulur; biri eksikse sürüm incelemeye gönderilemez.

| Form | Cevap | Not |
|---|---|---|
| Gizlilik politikası | `https://aaudraa.github.io/KeyKey/gizlilik/` | Sayfa herkese açık olmalı, PDF ya da düzenlenebilir belge olamaz. |
| Reklamlar | Uygulamamda reklam yok | |
| Uygulama erişimi | Tüm işlevler özel erişim gerekmeden kullanılabilir | Hesap yok; inceleyici ilk açılışta kendi ana parolasını oluşturur. Aşağıdaki notu ekle. |
| İçerik derecelendirmesi | IARC anketi, kategori "Yardımcı Program, Verimlilik, İletişim veya Diğer" | Şiddet, cinsellik, kumar, uyuşturucu yok. Kullanıcılar birbirleriyle içerik paylaşmıyor, konum paylaşılmıyor, dijital satın alma yok. Beklenen sonuç: herkes için (PEGI 3, USK 0). |
| Hedef kitle | 18 ve üstü | Çocuklara yönelik değil. 18 altı seçilirse Aileler politikası devreye girer. |
| Haber uygulaması | Hayır | |
| Veri güvenliği | [Veri güvenliği formu](veri-guvenligi.md) | |
| Devlet uygulaması | Hayır | |
| Finansal özellikler | Uygulamamda finansal özellik yok | Kart bilgisi yalnızca kullanıcının kendi kasasında saklanıp formlara doldurulur; ödeme, bankacılık, kredi ya da kripto para hizmeti yok. |
| Sağlık | Sağlık özelliği yok | |
| Reklam kimliği | Hayır, reklam kimliği kullanılmıyor | Manifest'te `AD_ID` izni yok. |

## Uygulama erişimi notu (İngilizce)

> No account or login is needed. On first launch, accept the terms and create a master password of your choice; every feature is then available. Sync is optional and uses the reviewer's own WebDAV server (e.g. Nextcloud); KeyKey has no server of its own. Screenshots are black because the app sets FLAG_SECURE to protect passwords.
