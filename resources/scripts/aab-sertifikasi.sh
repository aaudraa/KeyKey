#!/usr/bin/env bash
# İmzalı bir AAB'nin imza sertifikasının SHA-256 özetini küçük harfle, iki
# nokta olmadan yazar. İmzasız ya da birden çok imzacılı dosyada hata verir.
#
# Kullanım: aab-sertifikasi.sh <aab>
set -euo pipefail

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo "Kullanım: $0 <aab>" >&2
  exit 2
fi
if ! jarsigner -verify "$1" | grep -q '^jar verified\.'; then
  echo "HATA: $1 imzalı değil ya da imzası bozuk." >&2
  exit 1
fi
sums="$(keytool -printcert -jarfile "$1" | tr -d '\r' \
  | sed -n 's/^[[:space:]]*SHA256: //p' | tr -d ':' | tr 'A-F' 'a-f' | sort -u)"
if [[ "$(grep -c . <<< "$sums")" -ne 1 || ${#sums} -ne 64 ]]; then
  echo "HATA: tek bir SHA-256 sertifika özeti okunamadı." >&2
  exit 1
fi
echo "$sums"
