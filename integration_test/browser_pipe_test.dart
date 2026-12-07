import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Zen köprüsünün C++ tarafını gerçek Windows'ta sınar: KeyKey boruyu açar,
/// test köprüyü (keykey-tarayici.exe) Zen yerine kendisi başlatır, iki yönde
/// mesaj geçer. Hata ayıklama derlemesinde KeyKey'in başlattığı köprü kabul
/// edilir (yayın derlemesinde yalnızca Zen ya da Firefox). Kayıt defterindeki
/// köprü kaydı test bitince eski hâline döner. Elle çalıştırılır:
/// `flutter test -d windows integration_test/browser_pipe_test.dart`.
/// Tasarım: resources/docs/tarayici-eklentisi.md, "Parçalar".
final class _Events implements BrowserEventsApi {
  final connections = StreamController<(int, bool)>.broadcast();
  final messages = StreamController<(int, String)>.broadcast();

  @override
  void onConnection(int connection, bool open) =>
      connections.add((connection, open));

  @override
  void onMessage(int connection, String message) =>
      messages.add((connection, message));
}

const _key =
    r'HKCU\Software\Mozilla\NativeMessagingHosts\io.github.aaudraa.keykey';

Uint8List _frame(String json) {
  final body = utf8.encode(json);
  final length = ByteData(4)..setUint32(0, body.length, Endian.little);
  return Uint8List.fromList([...length.buffer.asUint8List(), ...body]);
}

/// Köprünün çıkışından bir mesaj okur.
Future<String> _readFrame(Stream<List<int>> output) async {
  final bytes = <int>[];
  await for (final chunk in output) {
    bytes.addAll(chunk);
    if (bytes.length >= 4) {
      final length = ByteData.sublistView(
        Uint8List.fromList(bytes.sublist(0, 4)),
      ).getUint32(0, Endian.little);
      if (bytes.length >= 4 + length) {
        return utf8.decode(bytes.sublist(4, 4 + length));
      }
    }
  }
  throw StateError('köprü mesaj göndermeden kapandı');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final events = _Events();
  BrowserEventsApi.setUp(events);
  final hostPath =
      '${File(Platform.resolvedExecutable).parent.path}\\keykey-tarayici.exe';

  String? previous;
  setUpAll(() async {
    final query = await Process.run('reg', ['query', _key, '/ve']);
    final match = RegExp(r'REG_SZ\s+(.+)').firstMatch('${query.stdout}');
    previous = match?.group(1)?.trim();
  });
  tearDownAll(() async {
    if (previous == null) {
      await Process.run('reg', ['delete', _key, '/f']);
    } else {
      await Process.run('reg', ['add', _key, '/ve', '/d', previous!, '/f']);
    }
  });

  testWidgets('köprü bağlanır, mesajlar iki yönde geçer', (tester) async {
    final api = BrowserApi();
    expect(await api.start(), isTrue);
    final manifest = await Process.run('reg', ['query', _key, '/ve']);
    expect('${manifest.stdout}', contains('io.github.aaudraa.keykey.json'));

    final opened = events.connections.stream
        .firstWhere((e) => e.$2)
        .timeout(const Duration(seconds: 10));
    final hello = events.messages.stream.first.timeout(
      const Duration(seconds: 10),
    );
    final host = await Process.start(hostPath, []);
    addTearDown(host.kill);
    final output = host.stdout.asBroadcastStream();
    host.stdin.add(_frame('{"v":1,"type":"hello","version":"test"}'));
    await host.stdin.flush();

    final (connection, _) = await opened;
    final (from, message) = await hello;
    expect(from, connection);
    expect(jsonDecode(message), {'v': 1, 'type': 'hello', 'version': 'test'});

    final reply = _readFrame(output).timeout(const Duration(seconds: 10));
    await api.send(connection, '{"v":1,"type":"vault","state":"locked"}');
    expect(jsonDecode(await reply), {
      'v': 1,
      'type': 'vault',
      'state': 'locked',
    });

    final closed = events.connections.stream
        .firstWhere((e) => e.$1 == connection && !e.$2)
        .timeout(const Duration(seconds: 10));
    await host.stdin.close();
    await closed;
    expect(await host.exitCode.timeout(const Duration(seconds: 10)), 0);
  });

  testWidgets('başka klasördeki köprü kopyası reddedilir', (tester) async {
    final api = BrowserApi();
    expect(await api.start(), isTrue);
    final temp = await Directory.systemTemp.createTemp('keykey-kopru');
    addTearDown(() => temp.delete(recursive: true));
    final copy = await File(hostPath).copy('${temp.path}\\keykey-tarayici.exe');

    var connected = false;
    final watch = events.connections.stream.listen((_) => connected = true);
    addTearDown(watch.cancel);
    final host = await Process.start(copy.path, []);
    addTearDown(host.kill);
    // Kopya sunucuyu keykey.exe olarak tanımaz ya da sunucu kopyayı
    // reddeder; iki durumda da köprü çıkar ve Dart'a bağlantı gelmez.
    host.stdin.add(_frame('{"v":1,"type":"hello","version":"sahte"}'));
    await host.stdin.flush().catchError((Object _) {});
    expect(await host.exitCode.timeout(const Duration(seconds: 10)), isNot(0));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(connected, isFalse);
  });
}
