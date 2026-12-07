# Windows PowerShell 5.1 Türkçe harfleri doğru okusun diye dosya BOM'lu UTF-8.
# check-windows-release.ps1'in testi: sahte Release klasörü ve sahte MSIX'le
# doğru paket geçer; fazla ya da eksik DLL ve fazladan yetki yayını durdurur.
#   powershell -ExecutionPolicy Bypass -File resources/scripts/check-windows-release-test.ps1
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$check = Join-Path $PSScriptRoot 'check-windows-release.ps1'
$template = Join-Path $PSScriptRoot '..\..\windows\packaging\AppxManifest.xml.in'
$work = Join-Path ([System.IO.Path]::GetTempPath()) ("keykey-denetim-testi-" + [guid]::NewGuid())
$failures = 0

$files = @('keykey.exe', 'keykey-tarayici.exe', 'flutter_windows.dll', 'libsodium.dll', 'sqlite3.dll', 'fzx.dll',
  'file_selector_windows_plugin.dll', 'dartjni.dll', 'concrt140.dll', 'msvcp140.dll',
  'msvcp140_1.dll', 'msvcp140_2.dll', 'msvcp140_atomic_wait.dll', 'msvcp140_codecvt_ids.dll',
  'vcruntime140.dll', 'vcruntime140_1.dll')

function New-FakeRelease([string]$dir) {
  New-Item -ItemType Directory -Force "$dir\data\flutter_assets" | Out-Null
  foreach ($f in $files + @('keykey.exp', 'keykey.lib', 'data\app.so', 'data\icudtl.dat')) {
    Set-Content -LiteralPath (Join-Path $dir $f) -Value 'x'
  }
}

function New-FakeMsix([string]$name, [string]$manifest) {
  $dir = Join-Path $work "$name-icerik"
  New-FakeRelease $dir
  Remove-Item "$dir\keykey.exp", "$dir\keykey.lib"
  New-Item -ItemType Directory "$dir\Assets" | Out-Null
  Set-Content "$dir\Assets\StoreLogo.png" 'x'
  [System.IO.File]::WriteAllText("$dir\AppxManifest.xml", $manifest)
  $msix = Join-Path $work "$name.msix"
  [System.IO.Compression.ZipFile]::CreateFromDirectory($dir, $msix)
  return $msix
}

function Test-Case([string]$label, [string]$path, [int]$expectedExit) {
  # 5.1'de yerel komutun hata çıktısı Stop'ta istisnaya dönüyor.
  $ErrorActionPreference = 'Continue'
  & powershell -NoProfile -ExecutionPolicy Bypass -File $check $path *> $null
  if ($LASTEXITCODE -eq $expectedExit) {
    Write-Output "geçti: $label"
  } else {
    Write-Output "KALDI: $label (çıkış $LASTEXITCODE, beklenen $expectedExit)"
    $script:failures++
  }
}

try {
  $good = Join-Path $work 'dogru'
  New-FakeRelease $good
  Test-Case 'doğru Release klasörü (derleme artıkları sayılmaz)' $good 0

  $extra = Join-Path $work 'fazla'
  New-FakeRelease $extra
  Set-Content "$extra\fazladan.dll" 'x'
  Test-Case 'fazladan DLL' $extra 1

  $hidden = Join-Path $work 'gizli'
  New-FakeRelease $hidden
  Set-Content "$hidden\gizli.dll" 'x'
  (Get-Item "$hidden\gizli.dll").Attributes = 'Hidden'
  Test-Case 'gizli öznitelikli fazladan DLL' $hidden 1

  $missing = Join-Path $work 'eksik'
  New-FakeRelease $missing
  Remove-Item "$missing\sqlite3.dll"
  Test-Case 'eksik sqlite3.dll' $missing 1

  $nested = Join-Path $work 'alt'
  New-FakeRelease $nested
  Set-Content "$nested\data\gizli.dll" 'x'
  Test-Case 'alt klasörde DLL' $nested 1

  $manifest = (Get-Content $template -Raw -Encoding UTF8).
    Replace('@IDENTITY_NAME@', 'aaudraa.KeyKey').Replace('@PUBLISHER_DISPLAY_NAME@', 'aaudraa').
    Replace('@PUBLISHER@', 'CN=aaudraa').Replace('@VERSION@', '1.15.0.0')
  Test-Case 'doğru MSIX' (New-FakeMsix 'dogru' $manifest) 0

  $internet = $manifest.Replace('<rescap:Capability Name="runFullTrust" />',
    '<rescap:Capability Name="runFullTrust" /><Capability Name="internetClient" />')
  Test-Case 'MSIX, internetClient yetkisi' (New-FakeMsix 'internet' $internet) 1

  $oldWindows = $manifest.Replace('MinVersion="10.0.22000.0"', 'MinVersion="10.0.17763.0"')
  Test-Case 'MSIX, Windows 10 en düşük sürüm' (New-FakeMsix 'eski' $oldWindows) 1
} finally {
  Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures -gt 0) { Write-Output "$failures vaka kaldı."; exit 1 }
Write-Output 'Bütün vakalar geçti.'
