import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Pencereyi gizlemenin arka plan kilidine ulaştığını gerçek Windows'ta
/// sınar. Flutter'ın motoru X'in gizlemesini (`SW_HIDE`) `hidden` olarak
/// bildirmez, yalnızca `inactive` der (2026-12-08); kilit bu yüzden C++'ın
/// `onWindowHidden` olayına bağlıdır. Kasaya dokunmaz. Masaüstü oturumu
/// ister; CI listesinde değil, elle çalıştırılır (kurulu KeyKey açıkken
/// `KEYKEY_TEST_INSTANCE=1` ile):
/// `flutter test -d windows integration_test/window_hide_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const user32 = '''
Add-Type -Namespace W -Name U -MemberDefinition @"
[DllImport("user32.dll")] public static extern bool PostMessageW(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int c);
"@
''';

  Future<void> win32(String command) async {
    final result = await Process.run('powershell', [
      '-NoProfile',
      '-Command',
      '$user32 $command',
    ]).timeout(const Duration(seconds: 30));
    expect(result.exitCode, 0, reason: '${result.stderr}');
  }

  testWidgets('X ile gizlemek, küçültmek ve geri açmak bildirilir', (
    tester,
  ) async {
    final api = DesktopApi();
    final bridge = DesktopBridge(api);
    await tester.pumpWidget(const MaterialApp(home: Text('gizleme')));
    await tester.pump();
    await api.setTrayTexts('Aç', 'Kilitle', 'Çık');
    await api.setCloseToTray(true);
    final handle = (await Process.run('powershell', [
      '-NoProfile',
      '-Command',
      '(Get-Process -Id $pid).MainWindowHandle',
    ])).stdout.toString().trim();
    expect(handle, isNot('0'));

    // Pencere gizliyken kare çizilmez: tester.pump yerine gerçek bekleme.
    var hidden = bridge.windowHidden.first.timeout(const Duration(seconds: 10));
    await win32('[void][W.U]::PostMessageW([IntPtr]$handle, 0x10, 0, 0)');
    await hidden;

    await win32('[void][W.U]::ShowWindow([IntPtr]$handle, 5)');
    await Future<void>.delayed(const Duration(seconds: 1));
    hidden = bridge.windowHidden.first.timeout(const Duration(seconds: 10));
    await win32('[void][W.U]::ShowWindow([IntPtr]$handle, 6)');
    await hidden;
    // Simge durumundan geri açmak "pencere açıldı" der: kilitliyse Hello
    // burada sorulur, kendiliğinden kilitlenince sorulmaz.
    final shown = bridge.showRequested.first.timeout(
      const Duration(seconds: 10),
    );
    await win32('[void][W.U]::ShowWindow([IntPtr]$handle, 9)');
    await shown;
  });
}
