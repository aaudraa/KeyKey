import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Kısayolla doldurmanın C++ köprüsünü gerçek Windows'ta sınar: deneme
/// penceresi (resources/scripts/yazma-deneme-penceresi.ps1) açılır, gerçek
/// kısayol gönderilir, KeyKey o pencereye yazar, pencere kapanınca
/// kutuların içeriği okunur. Kasaya dokunmaz. Masaüstü oturumu ister; CI
/// listesinde değil, elle çalıştırılır:
/// `flutter test -d windows integration_test/quick_fill_test.dart`. Başlangıç
/// testi kullanıcının Run anahtarına yazar ve eski durumu geri koyar.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'kısayol hedefi yakalar, kullanıcı adı ve parola o pencereye yazılır',
    (tester) async {
      final api = DesktopApi();
      final bridge = DesktopBridge(api);
      expect(await api.registerHotkey(0x2 | 0x4, 0x4C), isTrue);
      addTearDown(api.unregisterHotkey);

      final target = bridge.hotkeys.first.timeout(const Duration(seconds: 20));
      final window = await Process.start('powershell', [
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-File',
        'resources/scripts/yazma-deneme-penceresi.ps1',
        '-Kisayol',
        '-Sure',
        '8',
      ]);
      final output = window.stdout
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 40));

      final hit = await target;
      expect(hit.exeName, 'powershell.exe');
      expect(hit.title, 'KeyKey yazma denemesi');
      expect(hit.isBrowser, isFalse);
      expect(hit.focusKnown, isTrue);
      expect(hit.field, QuickFillField.usernameAndPassword);

      await api.enterQuickFill();
      final result = await api.type(
        TypeRequest(
          steps: [
            QuickFillStep.username,
            QuickFillStep.tab,
            QuickFillStep.password,
          ],
          username: 'furkan',
          password: 'Şifre-ığüİ1!',
          text: '',
          charDelayMillis: 0,
        ),
      );
      expect(result, TypeResult.ok);

      final text = await output;
      expect(text, contains('kullanici=[furkan]'));
      expect(text, contains('parola=[Şifre-ığüİ1!]'));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets('Esc ya da kilit (exitQuickFill) süren yazmayı keser', (
    tester,
  ) async {
    final api = DesktopApi();
    final bridge = DesktopBridge(api);
    expect(await api.registerHotkey(0x2 | 0x4, 0x4C), isTrue);
    addTearDown(api.unregisterHotkey);

    final target = bridge.hotkeys.first.timeout(const Duration(seconds: 20));
    final window = await Process.start('powershell', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      'resources/scripts/yazma-deneme-penceresi.ps1',
      '-Kisayol',
      '-Sure',
      '10',
    ]);
    final output = window.stdout
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 40));
    await target;

    await api.enterQuickFill();
    const password = 'abcdefghijklmnopqrstuvwxyz0123';
    final typing = api.type(
      TypeRequest(
        steps: [QuickFillStep.password],
        username: '',
        password: password,
        text: '',
        charDelayMillis: 150,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    await api.exitQuickFill();
    expect(await typing, isNot(TypeResult.ok));

    final text = await output;
    expect(text, isNot(contains(password)));
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets(
    'pencere odağı gidince kutuyu bırakan uygulamada (Discord gibi) odak '
    'geri verilir ve yazılır',
    (tester) async {
      final api = DesktopApi();
      final bridge = DesktopBridge(api);
      expect(await api.registerHotkey(0x2 | 0x4, 0x4C), isTrue);
      addTearDown(api.unregisterHotkey);

      final target = bridge.hotkeys.first.timeout(const Duration(seconds: 20));
      final window = await Process.start('powershell', [
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-File',
        'resources/scripts/yazma-deneme-penceresi.ps1',
        '-Kisayol',
        '-OdakBirak',
        '-Sure',
        '8',
      ]);
      final output = window.stdout
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 40));
      await target;

      // Seçim penceresi öne gelir: deneme penceresi kutuyu bırakır.
      await api.enterQuickFill();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final result = await api.type(
        TypeRequest(
          steps: [QuickFillStep.username],
          username: 'furkan',
          password: '',
          text: '',
          charDelayMillis: 0,
        ),
      );
      expect(result, TypeResult.ok);
      expect(await output, contains('kullanici=[furkan]'));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  for (final (name, flag, field) in [
    (
      'kademeli girişin ilk sayfası: yalnızca kullanıcı adı',
      '-TekKutu',
      QuickFillField.usernameOnly,
    ),
    (
      'kademeli girişin ikinci sayfası: parola kutusu',
      '-ParolaOdak',
      QuickFillField.password,
    ),
  ]) {
    testWidgets(name, (tester) async {
      final api = DesktopApi();
      final bridge = DesktopBridge(api);
      expect(await api.registerHotkey(0x2 | 0x4, 0x4C), isTrue);
      addTearDown(api.unregisterHotkey);

      final target = bridge.hotkeys.first.timeout(const Duration(seconds: 20));
      final window = await Process.start('powershell', [
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-File',
        'resources/scripts/yazma-deneme-penceresi.ps1',
        '-Kisayol',
        flag,
        '-Sure',
        '3',
      ]);
      addTearDown(window.kill);
      final hit = await target;
      expect(hit.focusKnown, isTrue);
      expect(hit.field, field);
      await window.exitCode.timeout(const Duration(seconds: 20));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  testWidgets('odaklı kutu yoksa focusKnown false', (tester) async {
    final api = DesktopApi();
    final bridge = DesktopBridge(api);
    expect(await api.registerHotkey(0x2 | 0x4, 0x4C), isTrue);
    addTearDown(api.unregisterHotkey);

    final target = bridge.hotkeys.first.timeout(const Duration(seconds: 20));
    final window = await Process.start('powershell', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      'resources/scripts/yazma-deneme-penceresi.ps1',
      '-Kisayol',
      '-Kutusuz',
      '-Sure',
      '3',
    ]);
    addTearDown(window.kill);
    final hit = await target;
    expect(hit.exeName, 'powershell.exe');
    expect(hit.focusKnown, isFalse);
    expect(hit.field, QuickFillField.unknown);
    await window.exitCode.timeout(const Duration(seconds: 20));
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('"Windows açılınca başlat" Run değerini yazar ve siler', (
    tester,
  ) async {
    final api = DesktopApi();
    const key = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
    Future<ProcessResult> query() =>
        Process.run('reg', ['query', key, '/v', 'KeyKey']);
    final before = await api.isRunAtStartup();
    addTearDown(() => api.setRunAtStartup(before));

    await api.setRunAtStartup(true);
    expect(await api.isRunAtStartup(), isTrue);
    final written = await query();
    expect(written.exitCode, 0);
    expect(written.stdout as String, contains('keykey.exe" --background'));

    await api.setRunAtStartup(false);
    expect(await api.isRunAtStartup(), isFalse);
    expect((await query()).exitCode, isNot(0));
  });
}
