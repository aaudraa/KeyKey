# Kısayolla doldurmanın denemesi için iki kutulu bir pencere
# (resources/planlar/2026-12-07-faz-7-masaustu-doldurma.md, Görev 4).
# Pencere kapanınca kutuların içeriği konsola yazılır.
#
# Elle: betiği çalıştır, ilk kutuya tıkla, KeyKey'in kısayoluna bas.
# Yönetici olarak açılan PowerShell'de KeyKey'in "yönetici" uyarısı denenir.
#
# Otomatik (integration_test/quick_fill_test.dart): -Kisayol ile pencere
# açılınca ilk kutu odaklanır ve Ctrl+Shift+L gönderilir; -Sure saniye
# sonra pencere kapanır.
param(
  [switch]$Kisayol,
  [int]$Sure = 0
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
$form.Controls.Add($user)
$form.Controls.Add($pass)
$form.Add_Shown({
  $form.Activate()
  $user.Focus()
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
