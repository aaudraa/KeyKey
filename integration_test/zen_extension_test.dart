import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keykey/core/platform/browser_link.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/autofill/application/browser_bridge.dart';
import 'package:keykey/features/autofill/application/quick_fill_controller.dart';
import 'package:keykey/features/autofill/domain/browser_frame.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:sodium/sodium_sumo.dart';

import '../test/support/fake_desktop_api.dart';
import '../test/support/fake_vault_service.dart';

/// Uçtan uca: gerçek Zen, gerçek eklenti, gerçek köprü ve boru. Zen
/// `web-ext run` ile **tek kullanımlık bir profille** açılır; kullanıcının
/// profiline dokunulmaz. Sayfa bu testin sunduğu bir giriş sayfasıdır
/// (`http://localhost`), kutulara yazılan değeri teste geri bildirir.
///
/// Yalnızca elle: `KEYKEY_ZEN_E2E` Zen'in yolunu verir, araç önceden
/// kurulur (`npm ci --ignore-scripts`, resources/scripts/eklenti):
/// `KEYKEY_ZEN_E2E="C:\Program Files\Zen Browser\zen.exe"
/// KEYKEY_TEST_INSTANCE=1 flutter test -d windows
/// integration_test/zen_extension_test.dart`.
/// Tasarım: resources/docs/tarayici-eklentisi.md, "Denemeler".
const _key =
    r'HKCU\Software\Mozilla\NativeMessagingHosts\io.github.aaudraa.keykey';

/// Yalnızca web-ext'in açtığı Zen: hata ayıklama sunucusuyla ve %TEMP%
/// altındaki profille. Kullanıcının kendi Zen'ine dokunmaz.
const _killTestZen = r'''
Get-CimInstance Win32_Process -Filter "Name='zen.exe'" |
  Where-Object { $_.CommandLine -like '*-start-debugger-server*' -and
                 $_.CommandLine -like '*\AppData\Local\Temp\*' } |
  ForEach-Object { taskkill /T /F /PID $_.ProcessId }
''';

const _page = '''
<!doctype html>
<meta charset="utf-8">
<title>KeyKey deneme girişi</title>
<form>
  <input id="u" type="email" autocomplete="username">
  <input id="p" type="password">
</form>
<!-- Faz 9: kayıt formu; sayfa doldurmadan sonra kendisi gönderir
     (requestSubmit tarayıcının gerçek submit olayını üretir). -->
<form id="kayit">
  <input id="ku" type="email" autocomplete="username">
  <input id="kp" type="password" autocomplete="new-password">
  <input id="kp2" type="password" autocomplete="new-password">
</form>
<script>
  // İçerik betiği sayfa yüklendikten sonra gelir; odak ondan sonra.
  setTimeout(() => document.getElementById('p').focus(), 2000);
  for (const id of ['u', 'p']) {
    document.getElementById(id).addEventListener('change', (e) =>
      fetch('/report?' + id + '=' + encodeURIComponent(e.target.value)));
  }
  document.getElementById('kayit').addEventListener('submit', (e) => {
    e.preventDefault();
    fetch('/report?submitted=1');
  });
  fetch('/kaydet-bekle').then(() => {
    document.getElementById('ku').value = 'yeni@example.com';
    document.getElementById('kp').value = 'yeni-parola';
    document.getElementById('kp2').value = 'yeni-parola';
    document.getElementById('kayit').requestSubmit();
  });
</script>
''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final zen = Platform.environment['KEYKEY_ZEN_E2E'];

  late SodiumSumo sodium;
  late HttpServer server;
  final reports = StreamController<Map<String, String>>.broadcast();
  // Sayfa kayıt formunu doldurmadan önce bunu bekler (Faz 9).
  final submitNow = Completer<void>();
  Process? webExt;
  String? previous;
  String? previousManifest;

  setUpAll(() async {
    if (zen == null) return;
    sodium = await SodiumSumoInit.init();
    final query = await Process.run('reg', ['query', _key, '/ve']);
    previous = RegExp(r'REG_SZ\s+(.+)')
        .firstMatch('${query.stdout}')
        ?.group(1)
        ?.trim();
    // Test kopyası köprü kaydını (JSON) kendi derlemesine yönlendirir; kurulu
    // KeyKey'in kaydı test bitince aynen geri yazılır.
    final manifest = previous == null ? null : File(previous!);
    if (manifest != null && manifest.existsSync()) {
      previousManifest = manifest.readAsStringSync();
    }
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
      ..listen((request) async {
        if (request.uri.path == '/kaydet-bekle') await submitNow.future;
        if (request.uri.path == '/report') {
          reports.add(request.uri.queryParameters);
        }
        request.response.headers.contentType = ContentType.html;
        unawaited(
          (request.response..write(request.uri.path == '/' ? _page : ''))
              .close(),
        );
      });
  });

  /// Temizlik testin içinde: integration_test sonucu son testten hemen
  /// sonra bildirir, süren bir tearDownAll yarıda kesilir.
  Future<void> cleanUp() async {
    if (webExt != null) {
      // Yalnızca bu testin açtığı web-ext ve onun Zen'i.
      await Process.run('taskkill', ['/T', '/F', '/PID', '${webExt!.pid}']);
    }
    // web-ext Zen'i ayrık başlatır; geçici profilli Zen komut satırından
    // tanınır (hata ayıklama sunucusu ve %TEMP% altındaki profil).
    await Process.run('powershell', ['-NoProfile', '-Command', _killTestZen]);
    await server.close(force: true);
    if (previous == null) {
      await Process.run('reg', ['delete', _key, '/f']);
    } else {
      await Process.run('reg', ['add', _key, '/ve', '/d', previous!, '/f']);
      if (previousManifest != null) {
        File(previous!).writeAsStringSync(previousManifest!);
      }
    }
  }

  testWidgets(
    'eklenti bağlanır, öneri ister ve kayıt sayfaya dolar',
    skip: zen == null,
    (tester) async {
      final service = FakeVaultService(sodium);
      final link = BrowserLink(BrowserApi());
      final origin = 'http://localhost:${server.port}';
      final container = ProviderContainer(
        overrides: [
          vaultServiceProvider.overrideWithValue(service),
          initialVaultStatusProvider.overrideWithValue(
            VaultOpen(service.newSession()),
          ),
          loginRepositoryFactoryProvider.overrideWithValue(
            (_) => FakeLoginRepository(
              items: [
                LoginItem(
                  id: Uint8List.fromList([1]),
                  content: const LoginContent(
                    name: 'Deneme',
                    username: 'furkan@example.com',
                    password: 'deneme-parolasi',
                    urls: ['http://localhost'],
                  ),
                  createdAt: DateTime(2026),
                  updatedAt: DateTime(2026),
                ),
              ],
            ),
          ),
          browserLinkProvider.overrideWithValue(link),
          desktopBridgeProvider.overrideWithValue(
            DesktopBridge(FakeDesktopApi(), listen: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(() => tester.runAsync(cleanUp));
      container
        ..listen(browserBridgeProvider, (_, _) {})
        ..listen(quickFillControllerProvider, (_, _) {})
        ..listen(loginsControllerProvider, (_, _) {});

      final suggest = link.messages
          .map((m) => (m.$1, jsonDecode(m.$2) as Map<String, Object?>))
          .firstWhere((m) => m.$2['type'] == 'suggest');
      final hello = link.messages
          .map((m) => jsonDecode(m.$2) as Map<String, Object?>)
          .firstWhere((m) => m['type'] == 'hello');
      await tester.runAsync(() async {
        // Kurulu KeyKey açıkken boru adı onda: test kopyası boruyu açamaz,
        // köprü kurulu KeyKey'e bağlanıp reddedilir ve test boşuna bekler.
        final others = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          [
            '(Get-Process keykey -ErrorAction SilentlyContinue |',
            'Where-Object { \$_.Id -ne $pid }).Count',
          ].join(' '),
        ]);
        expect(
          '${others.stdout}'.trim(),
          anyOf('', '0'),
          reason: 'Başka bir KeyKey açık: bildirim alanından Çık ile kapat.',
        );
        // Gerçek uygulama gibi bildirim alanı simgesi açık: simgenin
        // iletileri köprünün iletileriyle çakışmamalı (1.21.1'e kadar aynı
        // numaradaydılar ve simge köprünün olaylarını yutuyordu).
        await DesktopApi().setTrayTexts('Aç', 'Kilitle', 'Çık');
        // Boru sunucusu ve köprü kaydı.
        for (var i = 0; i < 50; i++) {
          if (container.read(browserBridgeProvider).available) break;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        expect(container.read(browserBridgeProvider).available, isTrue);

        final webExtCmd = File(
          r'resources\scripts\eklenti\node_modules\.bin\web-ext.cmd',
        ).absolute.path;
        webExt = await Process.start(webExtCmd, [
          'run',
          '--source-dir',
          File('extension/manifest.json').absolute.parent.path,
          '--firefox',
          zen!,
          '--start-url',
          '$origin/',
          '--no-reload',
          '--no-input',
        ], runInShell: true);
        unawaited(webExt!.stdout.drain<void>());
        unawaited(webExt!.stderr.drain<void>());

        final helloMessage = await hello.timeout(const Duration(minutes: 2));
        expect(helloMessage['version'], isA<String>());

        // Sayfa parola kutusuna odaklanır: liste öneri ister.
        final (connection, ask) = await suggest.timeout(
          const Duration(seconds: 30),
        );
        expect(ask['origin'], origin);
        expect(ask['field'], 'password');

        final frame = BrowserFrame.fromMessage(connection, ask)!;
        final bridge = container.read(browserBridgeProvider.notifier);

        // Köken tutmazsa hiçbir şey yazılmaz.
        final wrong = BrowserFrame(
          connection: frame.connection,
          tabId: frame.tabId,
          frameId: frame.frameId,
          origin: WebOrigin.parse('http://localhost:1')!,
        );
        final refused = await bridge.fill(
          wrong,
          const LoginContent(name: 'x', username: 'kotu', password: 'kotu'),
          [QuickFillStep.username, QuickFillStep.password],
        );
        expect(refused, TypeResult.windowChanged);

        final values = <String, String>{};
        final both = reports.stream.listen(values.addAll);
        final result = await bridge.fill(
          frame,
          const LoginContent(
            name: 'Deneme',
            username: 'furkan@example.com',
            password: 'deneme-parolasi',
          ),
          [QuickFillStep.username, QuickFillStep.password],
        );
        expect(result, TypeResult.ok);
        for (var i = 0; i < 50 && values.length < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        await both.cancel();
        expect(values, {'u': 'furkan@example.com', 'p': 'deneme-parolasi'});

        // Faz 9: sayfa kayıt formunu gönderir; eklenti KeyKey'e kaydetmeyi
        // sorar, KeyKey token verir ve şerit açılır (şeride tıklama gerçek
        // kullanıcı ister; o adım proje sahibinin denemesinde).
        final offer = link.messages
            .map((m) => jsonDecode(m.$2) as Map<String, Object?>)
            .firstWhere((m) => m['type'] == 'offer');
        submitNow.complete();
        final asked = await offer.timeout(const Duration(seconds: 30));
        expect(asked['origin'], origin);
        expect(asked['username'], 'yeni@example.com');
        expect(asked['password'], 'yeni-parola');
      });
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
