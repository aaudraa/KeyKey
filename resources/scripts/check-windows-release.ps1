# Windows PowerShell 5.1 Türkçe harfleri doğru okusun diye dosya BOM'lu UTF-8.
# Windows yayınının denetimi: Android'deki check-release-apk.sh'in karşılığı.
# Pakete giren dosyalar beklenen listeyle birebir aynı olmalı (fazlası da
# eksiği de hata); MSIX'te tek yetki runFullTrust.
#
# Kullanım:
#   powershell -ExecutionPolicy Bypass -File resources/scripts/check-windows-release.ps1 build\windows\x64\runner\Release
#   powershell -ExecutionPolicy Bypass -File resources/scripts/check-windows-release.ps1 build\windows\paket\KeyKey-1.15.0-windows-x64.msix
#
# Klasör verilirse kurucunun alacağı dosyalar denetlenir (kurucu .exp, .lib
# ve .pdb dosyalarını almaz). Tasarım: resources/docs/windows.md, "Paketleme".
param(
  [Parameter(Mandatory = $true)][string]$Path
)
$ErrorActionPreference = 'Stop'

# Paketin kökündeki dosyalar. Yeni bir yerel kütüphane bilerek eklenir:
# buraya ve resources/docs/bagimliliklar.md'ye.
$expected = @(
  'keykey.exe'                        # Çalıştırıcı (C++ köprüleri, içe aktarma kriptosu, Argon2)
  'keykey-tarayici.exe'               # Zen eklentisinin yerel köprüsü (windows/browser_host)
  'flutter_windows.dll'               # Flutter motoru
  'libsodium.dll'                     # sodium paketi
  'sqlite3.dll'                       # sqlite3 paketi, depodaki kaynaktan
  'fzx.dll'                           # flutter_zxing
  'file_selector_windows_plugin.dll'  # file_selector
  'dartjni.dll'                       # jni (path_provider_android'in bağımlılığı; Windows'ta yüklenmez)
  'concrt140.dll'                     # MSVC çalışma kitaplıkları
  'msvcp140.dll'
  'msvcp140_1.dll'
  'msvcp140_2.dll'
  'msvcp140_atomic_wait.dll'
  'msvcp140_codecvt_ids.dll'
  'vcruntime140.dll'
  'vcruntime140_1.dll'
)
# MSIX'in kendi dosyaları.
$msixMeta = @('AppxManifest.xml', 'AppxBlockMap.xml', '[Content_Types].xml', 'AppxSignature.p7x', 'resources.pri')
$buildLeftovers = @('*.exp', '*.lib', '*.pdb')

$errors = New-Object System.Collections.Generic.List[string]
function Add-Error([string]$message) { $script:errors.Add($message) }

$isMsix = (Test-Path $Path -PathType Leaf) -and $Path.ToLowerInvariant().EndsWith('.msix')
$temp = $null
if ($isMsix) {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $temp = Join-Path ([System.IO.Path]::GetTempPath()) ("keykey-msix-" + [guid]::NewGuid())
  [System.IO.Compression.ZipFile]::ExtractToDirectory((Resolve-Path $Path).Path, $temp)
  $root = $temp
} elseif (Test-Path $Path -PathType Container) {
  $root = (Resolve-Path $Path).Path
} else {
  Write-Error "HATA: '$Path' ne klasör ne .msix."
}

try {
  # Kök dosyaları.
  $files = Get-ChildItem -LiteralPath $root -File -Force | ForEach-Object { $_.Name }
  if ($isMsix) {
    $files = $files | Where-Object { $msixMeta -notcontains $_ }
  } else {
    $files = $files | Where-Object { $name = $_; -not ($buildLeftovers | Where-Object { $name -like $_ }) }
  }
  foreach ($f in $files) {
    if ($expected -notcontains $f) { Add-Error "beklenmeyen dosya: $f" }
  }
  foreach ($f in $expected) {
    if ($files -notcontains $f) { Add-Error "eksik dosya: $f" }
  }

  # Klasörler: yalnızca data (MSIX'te ayrıca Assets).
  $allowedDirs = @('data')
  if ($isMsix) { $allowedDirs += 'Assets' }
  foreach ($d in (Get-ChildItem -LiteralPath $root -Directory -Force)) {
    if ($allowedDirs -notcontains $d.Name) { Add-Error "beklenmeyen klasör: $($d.Name)" }
  }
  foreach ($f in @('app.so', 'icudtl.dat')) {
    if (-not (Test-Path (Join-Path $root "data\$f") -PathType Leaf)) { Add-Error "eksik dosya: data\$f" }
  }
  if (-not (Test-Path (Join-Path $root 'data\flutter_assets') -PathType Container)) {
    Add-Error 'eksik klasör: data\flutter_assets'
  }
  # Alt klasörlerde çalıştırılabilir kod olmamalı.
  $nested = Get-ChildItem -LiteralPath $root -Recurse -File -Force |
    Where-Object { @('.dll', '.exe') -contains $_.Extension.ToLowerInvariant() -and $_.DirectoryName -ne $root }
  foreach ($n in $nested) { Add-Error "alt klasörde çalıştırılabilir dosya: $($n.FullName.Substring($root.Length + 1))" }

  if ($isMsix) {
    [xml]$manifest = Get-Content -LiteralPath (Join-Path $root 'AppxManifest.xml') -Raw -Encoding UTF8
    $caps = @($manifest.Package.Capabilities.ChildNodes | Where-Object { $_.NodeType -eq 'Element' })
    $capNames = @($caps | ForEach-Object { "$($_.LocalName):$($_.Name)" })
    if ($capNames.Count -ne 1 -or $capNames[0] -ne 'Capability:runFullTrust') {
      Add-Error ("yetkiler yalnızca runFullTrust olmalı, bulunan: " + ($capNames -join ', '))
    }
    $device = $manifest.Package.Dependencies.TargetDeviceFamily
    if ($device.Name -ne 'Windows.Desktop' -or $device.MinVersion -ne '10.0.22000.0') {
      Add-Error "TargetDeviceFamily Windows.Desktop 10.0.22000.0 olmalı: $($device.Name) $($device.MinVersion)"
    }
    if ($manifest.Package.Identity.ProcessorArchitecture -ne 'x64') { Add-Error 'mimari x64 olmalı' }
    $apps = @($manifest.Package.Applications.Application)
    if ($apps.Count -ne 1 -or $apps[0].Executable -ne 'keykey.exe' -or
        $apps[0].EntryPoint -ne 'Windows.FullTrustApplication') {
      Add-Error 'tek uygulama: keykey.exe, Windows.FullTrustApplication'
    }
    if ($manifest.Package.Extensions -or $apps[0].Extensions) { Add-Error 'manifestte uzantı olmamalı' }
  }
} finally {
  if ($temp) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($errors.Count -gt 0) {
  foreach ($e in $errors) { [Console]::Error.WriteLine("HATA: $e") }
  exit 1
}
Write-Output "Windows yayın denetimi geçti: $Path"
