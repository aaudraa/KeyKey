#!/usr/bin/env bash
# Değişiklik günlüğünden bir sürümün bölümünü (başlığı olmadan) yazar.
# Bölüm "## <sürüm>" ile başlar, bir sonraki "## " satırında biter.
#
# Kullanım: surum-notu.sh <sürüm> <CHANGELOG.md>
set -euo pipefail

if [[ $# -ne 2 || ! -f "$2" ]]; then
  echo "Kullanım: $0 <sürüm> <CHANGELOG.md>" >&2
  exit 2
fi
notes="$(awk -v v="$1" '
  /^## / { if (on) exit; if ($2 == v) { on = 1; next } }
  on { print }
' "$2")"
if ! grep -q '[^[:space:]]' <<< "$notes"; then
  echo "HATA: $2 içinde $1 bölümü yok ya da boş." >&2
  exit 1
fi
printf '%s\n' "$notes"
