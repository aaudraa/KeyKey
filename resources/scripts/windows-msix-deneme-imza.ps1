# Windows PowerShell 5.1 Türkçe harfleri doğru okusun diye dosya BOM'lu UTF-8.
# Yalnızca yerel deneme: windows-paketle.ps1'in imzasız MSIX'ini tek
# kullanımlık, kendinden imzalı bir sertifikayla imzalar ve kurar. Store'a
# giden paket imzasızdır (Store imzalar); bu sertifika hiçbir yere gitmez.
# Sertifika makinenin güvenilen kişiler deposuna girer: Windows kullanıcı
# deposunu yetmez sayıyor (0x800B0109), imzasız MSIX'te de çalıştırılabilir
# dosyaya izin vermiyor (0x80073D2B). Bu yüzden bir kez UAC onayı ister;
# proje sahibi bilgisayarın başındayken çalıştırılır, iş bitince -Kaldir
# ile silinir (o da UAC ister).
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

function Invoke-Elevated([string]$command) {
  $p = Start-Process powershell -Verb RunAs -Wait -PassThru -ArgumentList '-NoProfile', '-Command', $command
  if ($p.ExitCode -ne 0) { throw "Yönetici komutu başarısız ($($p.ExitCode))." }
}

function Remove-TrialCerts {
  $mine = @(Get-ChildItem 'Cert:\CurrentUser\My' | Where-Object { $_.FriendlyName -eq $friendly })
  foreach ($c in $mine) {
    if (Test-Path "Cert:\LocalMachine\TrustedPeople\$($c.Thumbprint)") {
      Invoke-Elevated "Remove-Item 'Cert:\LocalMachine\TrustedPeople\$($c.Thumbprint)'"
      Write-Output "silindi: LocalMachine\TrustedPeople\$($c.Thumbprint)"
    }
    Remove-Item $c.PSPath
    Write-Output "silindi: CurrentUser\My\$($c.Thumbprint)"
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
Invoke-Elevated "Import-Certificate -FilePath '$cer' -CertStoreLocation 'Cert:\LocalMachine\TrustedPeople' | Out-Null"
Remove-Item $cer

$signed = [System.IO.Path]::ChangeExtension((Resolve-Path $Msix).Path, '.deneme-imzali.msix')
Copy-Item $Msix $signed -Force
& $signTool sign /q /fd SHA256 /sha1 $cert.Thumbprint $signed
if ($LASTEXITCODE -ne 0) { throw "signtool başarısız ($LASTEXITCODE)." }
Add-AppxPackage -Path $signed
Get-AppxPackage -Name $IdentityName | Select-Object Name, Version, InstallLocation, PackageFamilyName
