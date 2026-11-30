# KeyKey'i Windows'ta çalıştırır ya da derler; Google masaüstü istemcisinin
# kimliğini ve sırrını depoya koymadan --dart-define ile verir.
#
# Kullanım:
#   powershell -ExecutionPolicy Bypass -File resources/scripts/windows-calistir.ps1            # flutter run -d windows
#   powershell -ExecutionPolicy Bypass -File resources/scripts/windows-calistir.ps1 -Build     # flutter build windows --release
#   ... -Json D:\yol\istemci.json                                       # başka bir JSON
#
# JSON, Google Cloud'daki "Desktop app" istemcisinin indirilen dosyasıdır
# (resources/google-cloud/oauth.md). Bulunamazsa uygulama Drive'sız derlenir;
# Drive seçeneği "Bu derlemede Google Drive yok" der. Ek argümanlar flutter'a
# geçer (ör. -Extra '--debug').
param(
  [switch]$Build,
  [string]$Json = '',
  [string[]]$Extra = @()
)
$ErrorActionPreference = 'Stop'

if ($Json -eq '') {
  $found = Get-ChildItem -Path 'D:\KeyKey-Desktop-Json' -Filter '*.json' -ErrorAction SilentlyContinue |
    Select-Object -First 1
  if ($found) { $Json = $found.FullName }
}

$defines = @()
if ($Json -ne '' -and (Test-Path $Json)) {
  $client = (Get-Content -Raw -Path $Json | ConvertFrom-Json).installed
  if ($null -eq $client -or -not $client.client_id -or -not $client.client_secret) {
    throw "JSON'da 'installed.client_id' ve 'installed.client_secret' yok: masaüstü istemcisi mi?"
  }
  $defines += "--dart-define=KEYKEY_GOOGLE_DESKTOP_CLIENT_ID=$($client.client_id)"
  $defines += "--dart-define=KEYKEY_GOOGLE_DESKTOP_CLIENT_SECRET=$($client.client_secret)"
  Write-Host 'Google masaüstü istemcisi eklendi.'
} else {
  Write-Host 'Google masaüstü istemcisi bulunamadı; Drive olmadan derleniyor.'
}

if ($Build) {
  & flutter build windows --release @defines @Extra
} else {
  & flutter run -d windows @defines @Extra
}
exit $LASTEXITCODE
