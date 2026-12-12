#!/usr/bin/env bash
# play-dagitim.sh'in track dönüşümü için testler (ağ yok).
# Kullanım: bash resources/scripts/play-dagitim-test.sh
set -euo pipefail

betik="$(dirname "$0")/play-dagitim.sh"
hata=0

tam='{"track":"production","releases":[
  {"name":"1.1.0","versionCodes":["40"],"status":"inProgress","userFraction":0.2,"releaseNotes":[{"language":"tr-TR","text":"yeni"}]},
  {"name":"1.0.0","versionCodes":["30"],"status":"completed"}]}'
durdurulmus='{"track":"production","releases":[
  {"name":"1.1.0","versionCodes":["40"],"status":"halted","userFraction":0.2},
  {"name":"1.0.0","versionCodes":["30"],"status":"completed"}]}'
yalniz_tam='{"track":"production","releases":[{"name":"1.0.0","versionCodes":["30"],"status":"completed"}]}'

# sorgu <json> <jq ifadesi> <beklenen> <ad> <betik argümanları...>
sinan() {
  local girdi="$1" ifade="$2" beklenen="$3" ad="$4" cikti
  shift 4
  if ! cikti="$(bash "$betik" donustur "$@" <<< "$girdi" 2>/dev/null)"; then echo "FAIL: ${ad} (hata verdi)"; hata=1; return; fi
  [[ "$(jq -c "$ifade" <<< "$cikti" | tr -d '\r')" == "$beklenen" ]] || { echo "FAIL: ${ad} ($(jq -c "$ifade" <<< "$cikti"))"; hata=1; }
}
hatali() {
  local girdi="$1" ad="$2" kod=0
  shift 2
  bash "$betik" donustur "$@" <<< "$girdi" > /dev/null 2> "${TMPDIR:-/tmp}/play-dagitim-test.$$" || kod=$?
  if (( kod == 0 )); then echo "FAIL: ${ad} (hata beklenirdi)"; hata=1
  elif ! grep -q '^HATA: ' "${TMPDIR:-/tmp}/play-dagitim-test.$$"; then echo "FAIL: ${ad} (HATA: iletisi yok)"; hata=1; fi
  rm -f "${TMPDIR:-/tmp}/play-dagitim-test.$$"
}
S='[.releases[] | [.name, .status, .userFraction]]'

# oran 1: yalnızca o sürüm, completed, userFraction yok.
sinan "$tam" '.releases' '[{"name":"1.1.0","versionCodes":["40"],"status":"completed","releaseNotes":[{"language":"tr-TR","text":"yeni"}]}]' "oran 1" oran 1
sinan "$durdurulmus" '.releases | length' 1 "halted + oran 1" oran 1
sinan "$durdurulmus" '.releases[0].status' '"completed"' "halted + oran 1 durumu" oran 1
taslakli='{"track":"production","releases":[
  {"name":"1.2.0","versionCodes":["50"],"status":"draft"},
  {"name":"1.1.0","versionCodes":["40"],"status":"inProgress","userFraction":0.2},
  {"name":"1.0.0","versionCodes":["30"],"status":"completed"}]}'
sinan "$taslakli" "$S" '[["1.1.0","completed",null],["1.2.0","draft",null]]' "oran 1 taslağı korur" oran 1
sinan "$taslakli" "$S" '[["1.2.0","draft",null],["1.1.0","halted",0.2],["1.0.0","completed",null]]' "durdur taslağı korur" durdur
# oran <1: eski completed korunur.
sinan "$tam" "$S" '[["1.1.0","inProgress",0.5],["1.0.0","completed",null]]' "oran 0.5" oran 0.5
sinan "$tam" '.releases[0].releaseNotes[0].text' '"yeni"' "oran notları korur" oran 0.5
# halted yeniden başlar.
sinan "$durdurulmus" "$S" '[["1.1.0","inProgress",0.3],["1.0.0","completed",null]]' "halted + oran 0.3" oran 0.3
# durdur: inProgress -> halted, eskisi korunur, oran kalır.
sinan "$tam" "$S" '[["1.1.0","halted",0.2],["1.0.0","completed",null]]' "durdur" durdur
sinan "$tam" '.track' '"production"' "track alanı korunur" durdur
# hatalar
hatali "$yalniz_tam" "kademeli sürüm yok (oran)" oran 0.5
hatali "$yalniz_tam" "kademeli sürüm yok (oran 1)" oran 1
hatali "$yalniz_tam" "kademeli sürüm yok (durdur)" durdur
hatali '{"track":"production"}' "sürümsüz track" oran 0.5
hatali "$durdurulmus" "zaten durdurulmuş" durdur
hatali "$tam" "oran 0" oran 0
hatali "$tam" "oran 1.5" oran 1.5
hatali "$tam" "oran abc" oran abc
hatali "$tam" "oran yok" oran

(( hata == 0 )) && echo "play-dagitim: bütün testler geçti"
exit "$hata"
