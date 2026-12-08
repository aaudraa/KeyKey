import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/autofill/data/locked_site_index.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';

/// Gerçek Windows'ta: kilitliyken öneri listesi DPAPI ile şifrelenir ve
/// aynı kullanıcı geri açabilir; dosyada düz metin yoktur.
/// `KEYKEY_TEST_INSTANCE=1 flutter test -d windows
/// integration_test/locked_site_index_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('DPAPI ile yazılan liste geri okunur', (tester) async {
    await tester.runAsync(() async {
      final api = DesktopApi();
      final dir = Directory.systemTemp.createTempSync('kilitli');
      addTearDown(() => dir.deleteSync(recursive: true));
      final index = LockedSiteIndex(
        File('${dir.path}/kilitli_oneriler.bin'),
        api,
      );
      final vault = Uint8List.fromList([7, 7, 7]);
      await index.write(vault, [
        LoginItem(
          id: Uint8List.fromList([1]),
          content: const LoginContent(
            name: 'Deneme sitesi',
            username: 'furkan',
            password: 'gizli-parola',
            urls: ['https://example.com'],
          ),
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ]);
      final raw = String.fromCharCodes(index.file.readAsBytesSync());
      expect(raw, isNot(contains('Deneme sitesi')));
      expect(raw, isNot(contains('furkan')));

      final read = await index.read(vault);
      expect(read!.single.content.name, 'Deneme sitesi');
      expect(read.single.content.username, 'furkan');
      expect(read.single.content.password, isEmpty);

      // Bozulan dosya açılmaz.
      final bytes = index.file.readAsBytesSync();
      bytes[bytes.length ~/ 2] ^= 0xFF;
      index.file.writeAsBytesSync(bytes);
      expect(await index.read(vault), isNull);
    });
  });
}
