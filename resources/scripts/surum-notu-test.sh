#!/usr/bin/env bash
# surum-notu.sh için testler.
# Kullanım: bash resources/scripts/surum-notu-test.sh
set -euo pipefail

betik="$(dirname "$0")/surum-notu.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cat > "$work/g.md" <<'EOF'
# Değişiklik günlüğü

## 1.14.0

- Yeni şey.

## 1.13.0

- İlk sürüm.
- İkinci satır.
EOF

hata=0
beklenen="$(printf '\n- İlk sürüm.\n- İkinci satır.')"
[[ "$(bash "$betik" 1.13.0 "$work/g.md")" == "$beklenen" ]] || { echo "FAIL: son bölüm"; hata=1; }
[[ "$(bash "$betik" 1.14.0 "$work/g.md")" == "$(printf '\n- Yeni şey.')" ]] || { echo "FAIL: ilk bölüm"; hata=1; }
if bash "$betik" 1.1 "$work/g.md" 2>/dev/null; then echo "FAIL: olmayan sürüm"; hata=1; fi
if bash "$betik" 1.13 "$work/g.md" 2>/dev/null; then echo "FAIL: önek eşleşmemeli"; hata=1; fi
(( hata == 0 )) && echo "surum-notu: bütün testler geçti"
exit "$hata"
