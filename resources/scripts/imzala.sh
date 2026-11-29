#!/usr/bin/env bash
# İmzasız AAB'yi Google Play yükleme anahtarıyla imzalar (jarsigner) ve
# imzayı doğrular. Yayın iş akışı gerçek yükleme anahtarıyla, yayın provası
# tek kullanımlık anahtarla aynı betiği çalıştırır.
#
# Kullanım: imzala.sh <imzasız-aab> <imzalı-aab>
# Ortam: KEYKEY_UPLOAD_KEYSTORE, KEYKEY_UPLOAD_KEY_ALIAS,
#        KEYKEY_UPLOAD_KEYSTORE_PASSWORD, KEYKEY_UPLOAD_KEY_PASSWORD;
#        jarsigner PATH'te.
#
# Uygulamanın asıl imzasını Google Play atar (Play App Signing); bu imza
# yalnızca AAB'nin bizden geldiğini Play'e kanıtlar.
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Kullanım: $0 <imzasız-aab> <imzalı-aab>" >&2
  exit 2
fi
: "${KEYKEY_UPLOAD_KEYSTORE:?}" "${KEYKEY_UPLOAD_KEY_ALIAS:?}"
: "${KEYKEY_UPLOAD_KEYSTORE_PASSWORD:?}" "${KEYKEY_UPLOAD_KEY_PASSWORD:?}"

# Girdi imzasız olmalı: hata ayıklama anahtarıyla imzalı bir AAB'ye ikinci
# imza eklenirse Play onu reddeder (derleme KEYKEY_IMZASIZ=1 ile yapılır).
if jarsigner -verify "$1" | grep -q '^jar verified\.'; then
  echo "HATA: $1 zaten imzalı; KEYKEY_IMZASIZ=1 ile derlenmeli." >&2
  exit 1
fi

jarsigner -keystore "$KEYKEY_UPLOAD_KEYSTORE" \
  -storepass:env KEYKEY_UPLOAD_KEYSTORE_PASSWORD -keypass:env KEYKEY_UPLOAD_KEY_PASSWORD \
  -sigalg SHA256withRSA -digestalg SHA-256 \
  -signedjar "$2" "$1" "$KEYKEY_UPLOAD_KEY_ALIAS" >/dev/null
# -verify imzasız dosyada da 0 döner; çıktı denetlenir. -strict, Android
# anahtarları kendinden imzalı olduğu için her zaman uyarı verirdi.
if ! jarsigner -verify "$2" | grep -q '^jar verified\.'; then
  echo "HATA: AAB imzası doğrulanmadı." >&2
  exit 1
fi
echo "İmzalandı: $2"
