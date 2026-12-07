# Kısayolla doldurmanın denemesi için iki kutulu bir pencere
# (resources/planlar/2026-12-07-faz-7-masaustu-doldurma.md, Görev 4).
# Pencere kapanınca kutuların içeriği konsola yazılır.
#
# Elle: betiği çalıştır, ilk kutuya tıkla, KeyKey'in kısayoluna bas.
# Yönetici olarak açılan PowerShell'de KeyKey'in "yönetici" uyarısı denenir.
#
# Otomatik (integration_test/quick_fill_test.dart): -Kisayol ile pencere
# açılınca ilk kutu odaklanır ve Ctrl+Shift+L gönderilir; -Sure saniye
# sonra pencere kapanır. -OdakBirak ile pencere odağı gidince kutu odağı
# bırakır ve geri gelince odak bir düğmeye gider (Discord'un giriş ekranı
# gibi). -Kutusuz ile pencerede kutu yoktur (KeyKey odaklı kutuyu göremez).
param(
  [switch]$Kisayol,
  [int]$Sure = 0,
  [switch]$OdakBirak,
  [switch]$Kutusuz,
  [switch]$TekKutu,
  [switch]$ParolaOdak
)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Windows.Forms
$form = New-Object System.Windows.Forms.Form
$form.Text = 'KeyKey yazma denemesi'
$form.Width = 420
$form.Height = 200
$form.TopMost = $true
$user = New-Object System.Windows.Forms.TextBox
$user.Left = 20; $user.Top = 20; $user.Width = 360
$pass = New-Object System.Windows.Forms.TextBox
$pass.Left = 20; $pass.Top = 60; $pass.Width = 360
$pass.UseSystemPasswordChar = $true
if (-not $Kutusuz) {
  $form.Controls.Add($user)
  if (-not $TekKutu) { $form.Controls.Add($pass) }
}
if ($OdakBirak) {
  $button = New-Object System.Windows.Forms.Button
  $button.Left = 20; $button.Top = 100; $button.Text = 'OK'
  $form.Controls.Add($button)
  $form.Add_Deactivate({ $form.ActiveControl = $button })
}
$form.Add_Shown({
  $form.Activate()
  if ($ParolaOdak) { [void]$pass.Focus() } else { [void]$user.Focus() }
  if ($Kisayol) {
    Start-Sleep -Milliseconds 500
    [System.Windows.Forms.SendKeys]::SendWait('^+l')
  }
  if ($Sure -gt 0) {
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = $Sure * 1000
    $timer.Add_Tick({ $form.Close() })
    $timer.Start()
  }
})
$form.Add_FormClosed({
  [Console]::WriteLine("kullanici=[$($user.Text)]")
  [Console]::WriteLine("parola=[$($pass.Text)]")
})
[void]$form.ShowDialog()
