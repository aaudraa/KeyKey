# Windows PowerShell 5.1 Türkçe harfleri doğru okusun diye dosya BOM'lu UTF-8.
# Yalnızca yerel deneme: windows-paketle.ps1'in imzasız MSIX'ini tek
# kullanımlık, kendinden imzalı bir sertifikayla imzalar ve kurar. Store'a
# giden paket imzasızdır (Store imzalar); bu sertifika hiçbir yere gitmez.
# Sertifika kullanıcının güvenilen kişiler deposuna girer; proje sahibinin
# onayıyla çalıştırılır, iş bitince -Kaldir ile silinir.
#
#   powershell -ExecutionPolicy Bypass -File resources/scripts/windows-msix-deneme-imza.ps1 <msix>
#   powershell -ExecutionPolicy Bypass -File resources/scripts/windows-msix-deneme-imza.ps1 -Kaldir
#
# Sertifikanın konusu manifestteki yayıncıyla aynı olmalı (varsayılan CN=aaudraa).
param(
  [string]$Msix,
  [string]$Publisher = 'CN=aaudraa',
  [string]$IdentityName = 'aaudraa.KeyKey',
  [switch]$Kaldir
)
$ErrorActionPreference = 'Stop'
$friendly = 'KeyKey MSIX deneme'

function Remove-TrialCerts {
  foreach ($store in @('Cert:\CurrentUser\My', 'Cert:\CurrentUser\TrustedPeople')) {
    Get-ChildItem $store -ErrorAction SilentlyContinue |
      Where-Object { $_.FriendlyName -eq $friendly } |
      ForEach-Object { Remove-Item $_.PSPath; Write-Output "silindi: $store\$($_.Thumbprint)" }
  }
}

if ($Kaldir) {
  Get-AppxPackage -Name $IdentityName | ForEach-Object {
    Remove-AppxPackage $_.PackageFullName
    Write-Output "kaldırıldı: $($_.PackageFullName)"
  }
  Remove-TrialCerts
  exit 0
}
if (-not $Msix -or -not (Test-Path $Msix)) { throw 'MSIX dosyası verilmedi.' }

$kits = 'C:\Program Files (x86)\Windows Kits\10\bin'
$signTool = Get-ChildItem $kits -Directory -Filter '10.*' | Sort-Object { [version]$_.Name } -Descending |
  ForEach-Object { Join-Path $_.FullName 'x64\signtool.exe' } | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $signTool) { throw 'signtool.exe bulunamadı (Windows SDK).' }

# İki gün geçerli, yalnızca kod imzalama.
$cert = New-SelfSignedCertificate -Type Custom -Subject $Publisher -FriendlyName $friendly `
  -KeyUsage DigitalSignature -CertStoreLocation 'Cert:\CurrentUser\My' -NotAfter (Get-Date).AddDays(2) `
  -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
$cer = Join-Path ([System.IO.Path]::GetTempPath()) 'keykey-msix-deneme.cer'
Export-Certificate -Cert $cert -FilePath $cer | Out-Null
Import-Certificate -FilePath $cer -CertStoreLocation 'Cert:\CurrentUser\TrustedPeople' | Out-Null
Remove-Item $cer
# Güvenilen kişiler deposundaki kopyanın da adı olsun ki -Kaldir bulsun.
Get-ChildItem 'Cert:\CurrentUser\TrustedPeople' | Where-Object { $_.Thumbprint -eq $cert.Thumbprint } |
  ForEach-Object { $_.FriendlyName = $friendly }

$signed = [System.IO.Path]::ChangeExtension((Resolve-Path $Msix).Path, '.deneme-imzali.msix')
Copy-Item $Msix $signed -Force
& $signTool sign /q /fd SHA256 /sha1 $cert.Thumbprint $signed
if ($LASTEXITCODE -ne 0) { throw "signtool başarısız ($LASTEXITCODE)." }
Add-AppxPackage -Path $signed
Get-AppxPackage -Name $IdentityName | Select-Object Name, Version, InstallLocation, PackageFamilyName
