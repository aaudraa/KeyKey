#!/usr/bin/env bash
# windows-surum-notu.sh için testler.
# Kullanım: bash resources/scripts/windows-surum-notu-test.sh
set -euo pipefail

betik="$(dirname "$0")/windows-surum-notu.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
a="$(printf 'a%.0s' {1..64})"
b="$(printf 'b%.0s' {1..64})"
printf '%s  KeyKey-1.15.0-windows-x64.msix\r\n%s  KeyKey-1.15.0-windows-x64-kurulum.exe\r\n' "$a" "$b" > "$work/dogru.txt"
printf '%s  KeyKey-1.15.0-windows-x64.msix\n' "$a" > "$work/eksik.txt"
printf '%s  KeyKey-1.15.0-windows-x64.msix\n%s  baska.exe\n' "$a" "$b" > "$work/yanlis.txt"

hata=0
cikti="$(bash "$betik" "$work/dogru.txt")"
grep -q '^## Windows$' <<< "$cikti" || { echo "FAIL: başlık"; hata=1; }
grep -q "^$b  KeyKey-1.15.0-windows-x64-kurulum.exe$" <<< "$cikti" || { echo "FAIL: özet satırı (CR temizlenmeli)"; hata=1; }
grep -q 'KeyKey-1.15.0-windows-x64-kurulum.exe`):' <<< "$cikti" || { echo "FAIL: kurucu adı"; hata=1; }
grep -q 'Yine de çalıştır' <<< "$cikti" || { echo "FAIL: SmartScreen açıklaması"; hata=1; }
if bash "$betik" "$work/eksik.txt" 2>/dev/null; then echo "FAIL: eksik dosya listesi"; hata=1; fi
if bash "$betik" "$work/yanlis.txt" 2>/dev/null; then echo "FAIL: yanlış dosya adı"; hata=1; fi
if bash "$betik" "$work/yok.txt" 2>/dev/null; then echo "FAIL: olmayan dosya"; hata=1; fi
(( hata == 0 )) && echo "windows-surum-notu: bütün testler geçti"
exit "$hata"
