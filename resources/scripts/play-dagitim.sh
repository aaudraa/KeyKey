#!/usr/bin/env bash
# Play'deki production kanalının kademeli dağıtımını Google Play Developer
# API ile değiştirir. Servis hesabı JSON'ı PLAY_SERVICE_ACCOUNT_JSON ortam
# değişkeninden okunur; değer hiçbir yere yazılmaz, özel anahtar geçici bir
# dosyada tutulur ve çıkışta silinir.
#
# Kullanım:
#   play-dagitim.sh oran <x>   0 < x <= 1. 1: herkese (completed, userFraction
#                              silinir). 1'den küçük: inProgress + userFraction;
#                              durdurulmuş (halted) sürüm de böyle yeniden başlar.
#   play-dagitim.sh durdur     inProgress sürümü durdurur (halted).
#   play-dagitim.sh donustur oran <x> | donustur durdur
#                              Ağsız: stdin'deki track JSON'unu dönüştürüp yazar
#                              (test için).
# Hata: "HATA: ..." stderr'e, çıkış 1. Edit hata durumunda silinir.
set -euo pipefail

PAKET="io.github.aaudraa.keykey"
API="https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${PAKET}"

hata() {
  echo "HATA: $1" >&2
  exit 1
}

# Oranı doğrular, 0 < x <= 1 ise sade sayı olarak yazar.
oran_dogrula() {
  [[ "${1:-}" =~ ^[0-9]+(\.[0-9]+)?$ ]] || hata "oran '${1:-}' sayı değil; 0 ile 1 arasında bir sayı yaz (ör. 0.2, tam yayın için 1)."
  awk -v x="$1" 'BEGIN { exit !(x > 0 && x <= 1) }' || hata "oran '$1' aralık dışı; 0'dan büyük, en çok 1 olmalı."
  awk -v x="$1" 'BEGIN { printf "%.10g", x }'
}

# Saf dönüşüm: stdin'de track JSON'u, stdout'ta yeni track JSON'u.
# komut: oran | durdur; x: oran için doğrulanmış sayı.
# oran 1: eski completed sürüm düşer, Play Console'daki taslaklar (draft) kalır.
donustur() {
  local komut="$1" x="${2:-0}" cikti
  if ! cikti="$(jq --arg komut "$komut" --argjson x "$x" '
    (.releases // []) as $r
    | ($r | map(.status == "inProgress" or .status == "halted") | index(true)) as $i
    | if $i == null then error("kademeli dağıtımda sürüm yok")
      elif $komut == "durdur" then
        if $r[$i].status != "inProgress" then error("durdurulacak inProgress sürüm yok (sürüm zaten durdurulmuş)")
        else .releases = [$r | to_entries[] | if .key == $i then .value | .status = "halted" else .value end]
        end
      elif $x == 1 then
        .releases = [($r[$i] | .status = "completed" | del(.userFraction))] + [$r[] | select(.status == "draft")]
      else
        .releases = [$r | to_entries[] | if .key == $i then .value | .status = "inProgress" | .userFraction = $x else .value end]
      end
  ' 2>&1)"; then
    cikti="${cikti%%$'\n'*}"
    hata "${cikti#jq: error (at *): }"
  fi
  printf '%s\n' "$cikti"
}

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

gecici=""
edit=""
temizle() {
  local kod=$?
  if [[ -n "$edit" && -n "$gecici" && -f "$gecici/basliklar" ]]; then
    curl -sS -X DELETE -H @"$gecici/basliklar" -o /dev/null "${API}/edits/${edit}" || true
  fi
  [[ -z "$gecici" ]] || rm -rf "$gecici"
  return "$kod"
}

# istek <yöntem> <url> [gövde dosyası]: yanıt $gecici/yanit'a yazılır.
istek() {
  local yontem="$1" url="$2" govde="${3:-}" ek=()
  if [[ -n "$govde" ]]; then
    ek=(-H 'Content-Type: application/json' --data-binary @"$govde")
  elif [[ "$yontem" == "POST" ]]; then
    # Google gövdesiz POST'u Content-Length olmadan 411 ile reddeder.
    ek=(--data-binary '')
  fi
  if ! curl --fail-with-body -sS -X "$yontem" -H @"$gecici/basliklar" ${ek[@]+"${ek[@]}"} \
      -o "$gecici/yanit" "$url" 2> "$gecici/curl-hata"; then
    local mesaj
    mesaj="$(jq -r '.error.message // .error_description // .error // empty' "$gecici/yanit" 2>/dev/null || true)"
    hata "Play API ${yontem} ${url##*/} başarısız: ${mesaj:-$(head -n 1 "$gecici/curl-hata")}"
  fi
}

# Servis hesabıyla oturum açar, $gecici/basliklar dosyasına erişim başlığını yazar.
oturum_ac() {
  [[ -n "${PLAY_SERVICE_ACCOUNT_JSON:-}" ]] || hata "PLAY_SERVICE_ACCOUNT_JSON yok."
  local eposta simdi baslik talep imza
  eposta="$(jq -er '.client_email' <<< "$PLAY_SERVICE_ACCOUNT_JSON")" || hata "servis hesabı JSON'ında client_email yok."
  jq -er '.private_key' <<< "$PLAY_SERVICE_ACCOUNT_JSON" > "$gecici/anahtar.pem" || hata "servis hesabı JSON'ında private_key yok."
  simdi="$(date +%s)"
  baslik="$(printf '{"alg":"RS256","typ":"JWT"}' | b64url)"
  talep="$(jq -nc --arg iss "$eposta" --argjson iat "$simdi" \
    '{iss: $iss, scope: "https://www.googleapis.com/auth/androidpublisher", aud: "https://oauth2.googleapis.com/token", iat: $iat, exp: ($iat + 600)}' | b64url)"
  imza="$(printf '%s.%s' "$baslik" "$talep" | openssl dgst -sha256 -sign "$gecici/anahtar.pem" | b64url)" || hata "JWT imzalanamadı; private_key geçerli mi?"
  rm -f "$gecici/anahtar.pem"
  # Gövde dosyadan gider: imzalı talep komut satırında görünmez.
  printf 'grant_type=urn%%3Aietf%%3Aparams%%3Aoauth%%3Agrant-type%%3Ajwt-bearer&assertion=%s.%s.%s' "$baslik" "$talep" "$imza" > "$gecici/govde"
  if ! curl --fail-with-body -sS -X POST -d @"$gecici/govde" -o "$gecici/yanit" \
      https://oauth2.googleapis.com/token 2> "$gecici/curl-hata"; then
    hata "Google oturumu açılamadı: $(jq -r '.error_description // .error // empty' "$gecici/yanit" 2>/dev/null || true)"
  fi
  local belirtec
  belirtec="$(jq -er '.access_token' "$gecici/yanit")" || hata "Google erişim belirteci vermedi."
  [[ "${GITHUB_ACTIONS:-}" != "true" ]] || echo "::add-mask::${belirtec}"
  printf 'Authorization: Bearer %s\n' "$belirtec" > "$gecici/basliklar"
}

uygula() {
  local komut="$1" x="${2:-0}"
  umask 077
  gecici="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/play-dagitim.XXXXXX")"
  trap temizle EXIT
  oturum_ac
  printf '{}' > "$gecici/bos"
  istek POST "${API}/edits" "$gecici/bos"
  edit="$(jq -er '.id' "$gecici/yanit")" || hata "Play edit oluşturmadı."
  istek GET "${API}/edits/${edit}/tracks/production"
  donustur "$komut" "$x" < "$gecici/yanit" > "$gecici/yeni"
  istek PUT "${API}/edits/${edit}/tracks/production" "$gecici/yeni"
  istek POST "${API}/edits/${edit}:commit"
  edit=""
  case "$komut" in
    durdur) echo "Production dağıtımı durduruldu." ;;
    *) if [[ "$x" == "1" ]]; then echo "Production herkese açıldı (%100)."; else echo "Production dağıtım oranı: ${x}."; fi ;;
  esac
}

ana() {
  local x
  case "${1:-}" in
    oran)
      [[ $# -eq 2 ]] || hata "Kullanım: play-dagitim.sh oran <x>"
      x="$(oran_dogrula "$2")"
      uygula oran "$x" ;;
    durdur)
      [[ $# -eq 1 ]] || hata "Kullanım: play-dagitim.sh durdur"
      uygula durdur ;;
    donustur)
      case "${2:-}" in
        oran) x="$(oran_dogrula "${3:-}")"; donustur oran "$x" ;;
        durdur) donustur durdur ;;
        *) hata "Kullanım: play-dagitim.sh donustur oran <x> | donustur durdur" ;;
      esac ;;
    *) echo "Kullanım: $0 oran <x> | durdur" >&2; exit 2 ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  ana "$@"
fi
