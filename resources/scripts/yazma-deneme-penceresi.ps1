# Kısayolla doldurmanın elle denemesi için iki kutulu bir pencere
# (resources/planlar/2026-12-07-faz-7-masaustu-doldurma.md, Görev 4).
# Pencere kapanınca kutuların içeriği konsola yazılır. Yönetici olarak
# açılan PowerShell'de çalıştırılırsa KeyKey'in "yönetici" uyarısı denenir.
Add-Type -AssemblyName System.Windows.Forms
$form = New-Object System.Windows.Forms.Form
$form.Text = 'KeyKey yazma denemesi'
$form.Width = 420
$form.Height = 200
$user = New-Object System.Windows.Forms.TextBox
$user.Left = 20; $user.Top = 20; $user.Width = 360
$pass = New-Object System.Windows.Forms.TextBox
$pass.Left = 20; $pass.Top = 60; $pass.Width = 360
$form.Controls.Add($user)
$form.Controls.Add($pass)
$form.Add_FormClosed({
  Write-Output "kullanici=[$($user.Text)]"
  Write-Output "parola=[$($pass.Text)]"
})
[void]$form.ShowDialog()
