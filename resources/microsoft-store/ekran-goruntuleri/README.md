# Store ekran görüntüleri

Geniş pencere düzeninde, 1920 × 1080 PNG, örnek adlar "furkan" ve "keykey". Partner Center'da Türkçe sayfaya `-tr`, İngilizce sayfaya `-en` dosyaları sırayla yüklenir; `-koyu` olanlar koyu temayı gösterir.

| Dosya | Ekran |
|---|---|
| `01-kasa` | Parola listesi solda, seçilen kaydın ayrıntısı (2FA koduyla) sağda |
| `01-kasa-…-koyu` | Aynısı, koyu tema |
| `02-2fa` | 2FA kodları |
| `03-kartlar` | Kasa'nın kartlar bölümü ve kart ayrıntısı |
| `04-ayarlar` | Ayarlar: yedek durumu, Kilit, Gizlilik ve Yedek bölümleri |
| `05-uretici` | Yeni parola formunda parola üretici |

**Nasıl çekildi (2026-11-30, Faz 3 Görev 13; yeni tasarımla yeniden 2026-12-05, Faz 4; ayarların yeni düzeniyle yeniden 2026-12-06, 1.17.0):** KeyKey penceresi ekran yakalamasında siyah çıktığı için (`WDA_EXCLUDEFROMCAPTURE`) görüntüler ekrandan alınmadı. Depoya girmeyen geçici bir entegrasyon testi uygulamayı Windows'ta örnek verilerle (sahte kasa) açtı, 1280 × 720 mantıksal boyutta her durakta uygulamanın kendi katmanını (`OffsetLayer.toImage`, 1,5 kat) PNG'ye yazdı. Yeniden çekmek için aynı yol izlenir.
