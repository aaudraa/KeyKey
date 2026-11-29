#!/usr/bin/env bash
# Yayın APK'sının güvenlik kurallarına uyduğunu denetler.
# Kullanım: bash resources/scripts/check-release-apk.sh [apk-yolu]
set -euo pipefail

apk="${1:-build/app/outputs/flutter-apk/app-release.apk}"

# Yeni bir izin gerekirse buraya bilinçli olarak eklenmeli. Bütün uygulamaları
# görme izni (QUERY_ALL_PACKAGES) Google Play'in politikası gereği yok.
allowed_permissions=(
  "io.github.aaudraa.keykey.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
  # KeyKey ekrandayken başka uygulamaların bindirme pencerelerini gizlemek
  # (dokunma korsanlığı koruması, Android 12+). Normal izin, kullanıcıya
  # sorulmaz.
  "android.permission.HIDE_OVERLAY_WINDOWS"
  # Parmak iziyle açma. androidx.biometric ikisini de ekliyor.
  "android.permission.USE_BIOMETRIC"
  "android.permission.USE_FINGERPRINT"
  # QR okuma. Yalnızca tarama ekranında istenir. Kamera ve görsel seçici
  # kütüphanelerinin eklediği öbür izinler manifest'te bilerek kaldırıldı.
  "android.permission.CAMERA"
  # Yalnızca kullanıcının açtığı özellikler: sızıntı kontrolü, senkron ve
  # uygulamanın sitesini doğrulama; bkz. resources/docs/guvenlik-tasarimi.md.
  "android.permission.INTERNET"
)

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [[ -z "$sdk" ]]; then
  echo "HATA: ANDROID_HOME tanımlı değil." >&2
  exit 2
fi
if [[ ! -f "$apk" ]]; then
  echo "HATA: APK bulunamadı: $apk" >&2
  exit 2
fi

build_tools="$(find "$sdk/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
aapt2="$build_tools/aapt2"
[[ -x "$aapt2" ]] || aapt2="$build_tools/aapt2.exe"

failed=0
fail() {
  echo "HATA: $1"
  failed=1
}

permissions="$("$aapt2" dump permissions "$apk" | tr -d '\r' | sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p")"
echo "İzinler:"
while IFS= read -r permission; do
  [[ -z "$permission" ]] && continue
  echo "  $permission"
  allowed=0
  for candidate in "${allowed_permissions[@]}"; do
    [[ "$permission" == "$candidate" ]] && allowed=1
  done
  [[ "$allowed" == 1 ]] || fail "izin verilenler listesinde olmayan izin: $permission"
done <<< "$permissions"

if "$aapt2" dump badging "$apk" | grep -q 'application-debuggable'; then
  fail "APK debuggable olarak derlenmiş."
fi

manifest="$("$aapt2" dump xmltree --file AndroidManifest.xml "$apk" | tr -d '\r')"
if ! grep -Eq 'allowBackup\([^)]*\)=(false|\(type 0x12\)0x0)' <<< "$manifest"; then
  fail "allowBackup kapalı değil."
fi
if ! grep -q 'android:dataExtractionRules' <<< "$manifest"; then
  fail "dataExtractionRules tanımlı değil."
fi
# Şifresiz (http://) trafik kapalı olmalı ve ağ güvenlik yapılandırması
# yalnızca sistem sertifikalarına güvenmeli. Bu ayarlar platform kodunu
# korur; Dart'ın HttpClient'ı onlara bağlı değil, https'i istemci kendisi
# zorlar (pwned_passwords_client.dart).
if ! grep -Eq 'usesCleartextTraffic\([^)]*\)=(false|\(type 0x12\)0x0)' <<< "$manifest"; then
  fail "usesCleartextTraffic kapalı değil."
fi
if ! grep -q 'android:networkSecurityConfig' <<< "$manifest"; then
  fail "networkSecurityConfig tanımlı değil."
fi

# Flutter'ın derin bağlantısı KeyKey'in her etkinliğinde kapalı olmalı; yoksa
# başka bir uygulama adres taşıyan niyetle KeyKey'i istediği ekrana
# götürebilir. Kütüphanelerin etkinlikleri (Google Play hizmetlerinin
# yetkilendirme etkinlikleri, Drive senkronu) Flutter etkinliği değildir;
# onlar dışa kapalı olmalı.
bad_activities=$(awk '
  function finish() {
    if (!act) return
    if (name ~ /^io[.]github[.]aaudraa[.]keykey[.]/) { own++; if (!off) printf "%s ", name }
    else if (exported) printf "%s ", name
    act = 0
  }
  /E: (activity|activity-alias|service|receiver|provider) / {
    finish()
    if ($0 ~ /E: activity /) { act = 1; name = ""; exported = 0; off = 0; named = 0; f = 0 }
    next
  }
  act && !named && /android:name[(]/ { match($0, /="[^"]*"/); name = substr($0, RSTART + 2, RLENGTH - 3); named = 1; next }
  act && /android:exported[(]/ { if ($0 ~ /=true|0xffffffff/) exported = 1 }
  act && /flutter_deeplinking_enabled/ { f = 1; next }
  act && f && /:value[(]/ { if ($0 ~ /(=false|0x0)$/) off = 1; f = 0 }
  END { finish(); if (own == 0) printf "KeyKey-etkinliği-yok" }
' <<< "$manifest")
if [[ -n "$bad_activities" ]]; then
  fail "Derin bağlantısı açık KeyKey etkinliği ya da dışa açık kütüphane etkinliği: $bad_activities"
fi

# İçerik denetimleri açılmış APK üzerinde yapılır.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
unzip -q -o "$apk" -d "$work"

# R8: kendi paketimizden adı korunan sınıflar yalnızca manifestteki
# bileşenler olabilir (Android onları adıyla bulur). Tek istisna JNI
# sınıfları: yerel kod onları ve `native` yöntemlerini adıyla bağlar
# (Argon2Native: KeePass dosyaları). R8 kapanırsa bütün sınıf adları
# görünür ve bu denetim düşer.
components="$(grep -oE ':name\([^)]*\)="io\.github\.aaudraa\.keykey\.[A-Za-z0-9_.$]+"' <<< "$manifest" \
  | sed -E 's/.*="([^"]+)"/\1/' | sort -u)"
components+=$'\nio.github.aaudraa.keykey.Argon2Native'
kept="$(cat "$work"/classes*.dex | grep -aoE 'Lio/github/aaudraa/keykey/[A-Za-z0-9_/$]+;' \
  | sed -E 's/^L//; s/;$//; s|/|.|g' | sort -u || true)"
echo "Adı korunan sınıflar:"
while IFS= read -r class; do
  [[ -z "$class" ]] && continue
  echo "  $class"
  grep -qxF "$class" <<< "$components" || fail "R8 bu sınıfın adını korumuş, manifestte değil: $class"
done <<< "$kept"
[[ -n "$kept" ]] || fail "dex'te MainActivity bulunamadı; APK yapısı beklenmedik."

# Yerel kütüphanelerde hata ayıklama bölümü ve tam sembol tablosu olmamalı.
# Kalan dinamik semboller, kütüphanenin Dart'tan çağrılabilmesi için gerekir.
readelf="$(find "$sdk/ndk" -path '*/toolchains/llvm/prebuilt/*/bin/llvm-readelf*' 2>/dev/null | sort -V | tail -n 1 || true)"
if [[ -z "$readelf" ]]; then
  fail "llvm-readelf bulunamadı ($sdk/ndk); yerel kütüphaneler denetlenemedi."
else
  libs=0
  while IFS= read -r so; do
    libs=$((libs + 1))
    # Okunamayan dosya geçmiş sayılmasın.
    if ! sections="$("$readelf" -S -W "$so")"; then
      fail "okunamayan yerel kütüphane: ${so#"$work"/}"
    elif grep -qE '\.(debug_[a-z_]+|symtab)\b' <<<"$sections"; then
      fail "hata ayıklama bilgisi içeren kütüphane: ${so#"$work"/}"
    fi
  done < <(find "$work/lib" -name '*.so')
  echo "Yerel kütüphaneler: $libs dosya denetlendi."
fi

# Yayına girmemesi gereken dosyalar.
forbidden="$(cd "$work" && find . -type f \( -iname '*.jks' -o -iname '*.keystore' -o -iname '*.p12' \
  -o -iname '*.pem' -o -iname '.env' -o -iname '*.keykey' -o -iname 'DebugProbesKt.bin' \
  -o -path '*fixtures*' \) | sed 's|^\./||')"
[[ -z "$forbidden" ]] || fail "yayına girmemesi gereken dosyalar: $(tr '\n' ' ' <<< "$forbidden")"

# Testlerde ve elle denemelerde kullanılan parolalar, anahtarlar ve kullanıcı
# adları APK'nın hiçbir dosyasında geçmemeli. Değer yazılmaz, yalnızca dosya.
values="$(dirname "$0")/deneme-degerleri.txt"
leaks="$(grep -vE '^\s*(#|$)' "$values" | grep -rlaiF -f - "$work" | sed "s|^$work/||" || true)"
[[ -z "$leaks" ]] || fail "deneme değeri içeren dosyalar: $(tr '\n' ' ' <<< "$leaks")"

if [[ "$failed" != 0 ]]; then
  echo "Sonuç: BAŞARISIZ"
  exit 1
fi
echo "Sonuç: tamam"
