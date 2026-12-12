# Play'e otomatik yükleme

Yayın zinciri imzalı AAB'yi, `mapping.txt`'yi ve "Yenilikler" metinlerini Google Play Developer API ile seçtiğin kanala kendisi yükler; Play Console'a elle dosya taşımazsın. Aşağıdaki 1-3. bölümler proje sahibinin **tek seferlik** adımlarıdır.

Cloud ve Play Console'un menü adları Türkçe verilmiştir; konsol İngilizce açılırsa aynı sıradaki karşılıkları seç.

## 1. Google Cloud'da servis hesabı

1. [console.cloud.google.com](https://console.cloud.google.com) → üstteki proje seçici → KeyKey projesi (Drive OAuth için zaten açıldı, bkz. [`google-cloud/oauth.md`](../google-cloud/oauth.md)).
2. **API'ler ve Hizmetler → Kitaplık** → "Google Play Android Developer API" → **Etkinleştir**.
3. **IAM ve Yönetici → Hizmet hesapları → Hizmet hesabı oluştur**. Ad: `keykey-play-yukleme`. Cloud rolü **verme**; yetkiyi Play Console'dan vereceksin.
4. Oluşan hesabı aç → **Anahtarlar → Anahtar ekle → Yeni anahtar oluştur → JSON**. Dosya bilgisayarına iner.
5. Hesabın e-posta adresini not et (`keykey-play-yukleme@<proje>.iam.gserviceaccount.com`).

Kuruluş politikası anahtar oluşturmayı engellerse (**Anahtar oluşturma devre dışı** hatası), kuruluş yöneticisinden `iam.disableServiceAccountKeyCreation` politikasını bu proje için kaldırmasını iste; kişisel hesapta genelde bu engel yoktur.

## 2. Play Console'da izin

1. Play Console → **Kullanıcılar ve izinler → Yeni kullanıcıları davet et**.
2. E-posta: servis hesabının adresi (`...@...iam.gserviceaccount.com`).
3. **Uygulama izinleri** sekmesi → **Uygulama ekle** → yalnızca KeyKey. Şunları işaretle:
   - **Sürümleri test kanallarına yayınla** (Release apps to testing tracks): iç ve kapalı test yüklemeleri için.
   - **Sürümleri üretime yayınla, cihazları hariç tut ve Play App Signing'i kullan** (Release to production, exclude devices, and use Play App Signing): production'a yükleme, oranı değiştirme ve durdurma için.
   - Uygulamayı görmek için gereken izin (**Uygulama bilgilerini görüntüle ve rapor indir**, View app information and download bulk reports) zaten seçili gelir; kalsın.
4. **Hesap izinleri** sekmesinde hiçbir şey seçme.
5. **Kullanıcıyı davet et**.

Notlar:

- Menü ve izin adları Play Console'da değişebilir; parantez içindeki İngilizce adlar aramak içindir.
- İznin etkili olması 24 saate kadar sürebilir. Hemen denersen API yetki hatası verir; bekleyip yeniden dene.
- Üretim izni isteğe bağlıdır: vermezsen `production` kanalına yükleme, `play-oran` ve `play-durdur` API'de yetki hatasıyla durur, test kanalları çalışmaya devam eder. İstersen yalnızca **Sürümleri test kanallarına yayınla** ile başla, üretime geçince üretim iznini sonradan ekle. Üretim iznini ileride yine Play Console'dan geri alabilirsin.

## 3. Anahtarı GitHub'a koy

Anahtar yalnızca `yayin` ortamının gizli değerlerinde durur (yükleme anahtarının yanında). Ortam yalnızca `v*` etiketlerine açıktır. Yükleme ve dağıtım işleri de bu ortamda çalışır; ortamda onaylayıcı tanımlıysa her iş onay bekler.

1. GitHub → repo **Settings → Environments → yayin → Environment secrets → Add secret**. Ad: `KEYKEY_PLAY_SERVICE_ACCOUNT_JSON`, değer: JSON dosyasının tamamı. Ya da JSON dosyasının olduğu klasörde **Git Bash ya da cmd'den** (PowerShell borusu metnin başına görünmez bir U+FEFF (BOM) ekleyebilir; 1.15.0'da başka bir gizli değerde böyle oldu, bkz. [yayın belgesi](../docs/yayin.md#windows-1150den)):

   ```sh
   gh secret set KEYKEY_PLAY_SERVICE_ACCOUNT_JSON --env yayin < dosya.json
   ```

2. JSON dosyasını bilgisayarından sil. Anahtar Google'da yeniden üretilebilir; repoya asla koyma.

## 4. Kanal ve oran

Kanal ve oran depo değişkeni değil, yayını başlatırken verdiğin girdilerdir. Etiketi gönderdikten sonra yayını elle başlat:

| Girdi | Anlamı | Varsayılan |
|---|---|---|
| `kanallar` | Virgülle ayrılmış Play kanalları: `internal` (iç test), `alpha` (Play'in varsayılan kapalı test kanalının API adı), `production` ya da Play Console'da adı verilmiş özel bir kapalı test kanalının adı (harf, rakam, `-`, `_`). | `alpha` |
| `oran` | Yalnızca `production` için başlangıç oranı (ör. `0.2`). | boş (`0.2`) |

```sh
# Yalnızca kapalı test (varsayılan)
gh workflow run yayin.yml --ref v1.24.0

# İç test ve kapalı test, aynı sürüm tek koşuda
gh workflow run yayin.yml --ref v1.24.0 -f kanallar=internal,alpha

# Üretim: %20 ile başlar
gh workflow run yayin.yml --ref v1.24.0 -f kanallar=production -f oran=0.2
```

GitHub arayüzünden: **Actions → Yayın → Run workflow** → **Use workflow from** listesinden etiketi (`v1.24.0`) seç → girdileri doldur → **Run workflow**. `main` seçilirse zincir sürüm uyuşmazlığıyla durur (`yayin` ortamı da yalnızca etiketlere açıktır).

Kurallar:

- Test kanallarında sürüm herkese (`completed`) açılır; `oran` verilirse uyarıyla yok sayılır.
- `production` her zaman kademeli başlar ve listede tek başına olmalıdır (yükleme adımı tek bir durumu bütün kanallara uygular). `oran` boşsa `0.2`; en çok `0.5`: daha büyük bir değer (`1` dahil) uyarıyla `0.5`'e indirilir. Geçersiz değer (`0`, `abc`, `1.5`) zinciri onaydan önce durdurur.
- Özel kapalı test kanalının adını Play Console'da **Test → Kapalı test** altında, kanalın adından oku. API adının büyük küçük harfi birebir aynı olmayabilir; emin değilsen ilk denemede hata mesajına bak ve gerekirse küçük harfle dene.
- Aynı sürüm kodu ikinci koşuda yeniden yüklenemez: tüm kanalları tek koşuda ver (`kanallar=internal,alpha`). Kapalı testteki bir sürümü sonradan üretime almak için Play Console'u kullan: **Üretim → Yeni sürüm → Kitaplıktan ekle** (Play'e daha önce yüklenen AAB'yi seçersin).

### Kademeli dağıtımı yönetmek

Production'daki dağıtımı Play Console'dan (**Üretim → Sürümler → Dağıtımı yönet**) ya da bu iş akışlarıyla yönet. İkisi de `yayin` ortamında çalıştığı için bir `v*` etiketi üzerinde başlatılır: son yayının etiketini ver. İş akışı dosyaları o etikette bulunmalı; yani bu özellikten sonra çıkan sürümlerin etiketlerini kullan.

```sh
# Oranı %50'ye çıkar
gh workflow run play-oran.yml --ref v1.24.0 -f oran=0.5

# Herkese aç (%100)
gh workflow run play-oran.yml --ref v1.24.0 -f oran=1

# Dağıtımı durdur (halted)
gh workflow run play-durdur.yml --ref v1.24.0

# Durdurulmuş dağıtımı yeniden başlat (oranı yeniden ver)
gh workflow run play-oran.yml --ref v1.24.0 -f oran=0.2
```

Üretimde ilk oran çoğunlukla `0.2`'dir; sorun görünmüyorsa oranı artır, görünüyorsa durdur. `play-oran` ve `play-durdur` yalnızca production kanalına bakar.

## 5. Nasıl çalışır

[`yayin.yml`](../../.github/workflows/yayin.yml) elle başlatılır (etiket gönderilmesi tek başına yayın başlatmaz):

1. **Derleme işi** (onaydan önce, anahtarsız): kanal ve oran doğrulanır ([`play-ayarlari.sh`](../scripts/play-ayarlari.sh)). Hatalı girdi, onay beklemeden durdurur. Yayın provası da bunu çalıştırır; provada Play'e hiçbir şey yüklenmez.
2. **İmza işi** (`yayin` ortamı): imzalar ve denetler. Bu işte Play anahtarı yoktur.
3. **`play` işi** (imza bitince, yine `yayin` ortamı): `dist` artifact'indeki imzalı AAB'yi, `mapping.txt`'yi ve `fastlane/metadata/android/{en-US,tr-TR}/changelogs/<derleme numarası>.txt` metinlerini yükler. `KEYKEY_PLAY_SERVICE_ACCOUNT_JSON` yoksa iş uyarı verip yüklemeyi atlar, yeşil biter; AAB'yi taslak GitHub sürümünden elle yüklersin. Taslak sürüm `play` işinden bağımsız oluşur.

Başarısız bir yüklemeyi yeniden denerken dikkat: Play'e bir kez kabul edilen derleme numarası (`versionCode`) bir daha yüklenemez. Yükleme hiç kabul edilmediyse (ör. izin hatası) iş akışını yeniden çalıştırmak yeter. Dosya kabul edildi ama kanala atama yarıda kaldıysa Play Console'dan elle tamamla ya da derleme numarasını artırıp yeni sürüm çıkar.

### Yöntem

Yükleme [`r0adkll/upload-google-play`](https://github.com/r0adkll/upload-google-play) action'ıyla yapılır; commit SHA'sına sabitlidir (v1.1.5, `e738b9dd8f2476ea806d921b64aacd24f34515a5`), yani etiket sonradan başka koda taşınamaz. Dependabot (`github-actions`) yeni sürümleri PR olarak önerir.

Fastlane yerine bu action seçildi: fastlane çalışma anında Ruby ve yaklaşık 80 gem kurar, kökte `Gemfile` ve `Gemfile.lock` ister. Action tek dosyadır, SHA ile değişmez, Dependabot güncelliyor. Oran ve durdurma için ayrı bir betik ([`play-dagitim.sh`](../scripts/play-dagitim.sh)) doğrudan Play Developer API'yi çağırır (`curl`, `jq`, `openssl`); ek bağımlılık yoktur.

## 6. Anahtar sızarsa

1. Google Cloud'da **IAM ve Yönetici → Hizmet hesapları → keykey-play-yukleme → Anahtarlar** → sızan anahtarı **Sil**.
2. Aynı yerde yeni bir JSON anahtarı üret ve `yayin` ortamındaki `KEYKEY_PLAY_SERVICE_ACCOUNT_JSON` değerini güncelle ([3. bölüm](#3-anahtarı-githuba-koy)). Eski JSON dosyasını sil.
3. İstersen Play Console → **Kullanıcılar ve izinler**'den servis hesabını kaldır; yeniden davet etmeden Play'e yükleme çalışmaz.
