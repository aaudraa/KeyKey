import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/autofill/data/locked_site_index.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';

import '../../../support/fake_desktop_api.dart';

void main() {
  late Directory dir;
  late FakeDesktopApi api;
  late LockedSiteIndex index;
  final vault = Uint8List.fromList([1, 2, 3]);

  LoginItem item(int id, LoginContent content) => LoginItem(
    id: Uint8List.fromList([id]),
    content: content,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  final items = [
    item(
      1,
      const LoginContent(
        name: 'GitHub',
        username: 'furkan',
        password: 'gizli-parola',
        notes: 'gizli-not',
        urls: ['https://github.com'],
      ),
    ),
    // Adresi olmayan (uygulama) kayıt listeye girmez.
    item(
      2,
      const LoginContent(name: 'Steam', username: 'furkan', password: 'x'),
    ),
  ];

  setUp(() {
    dir = Directory.systemTemp.createTempSync('kilitli');
    api = FakeDesktopApi();
    index = LockedSiteIndex(File('${dir.path}/kilitli_oneriler.bin'), api);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('yazılan liste aynı kasa için okunur; parola ve not yok', () async {
    await index.write(vault, items);
    final read = await index.read(vault);
    expect(read, hasLength(1));
    expect(read!.single.id, [1]);
    expect(read.single.content.name, 'GitHub');
    expect(read.single.content.username, 'furkan');
    expect(read.single.content.urls, ['https://github.com']);
    expect(read.single.content.password, isEmpty);

    final plain = utf8.decode(
      (await api.unprotectForUser(index.file.readAsBytesSync()))!,
    );
    expect(plain, isNot(contains('gizli-parola')));
    expect(plain, isNot(contains('gizli-not')));
  });

  test('dosya şifreli: düz metin dosyada görünmez', () async {
    await index.write(vault, items);
    final raw = latin1.decode(index.file.readAsBytesSync());
    expect(raw, isNot(contains('"name"')));
  });

  test('başka kasanın listesi okunmaz', () async {
    await index.write(vault, items);
    expect(await index.read(Uint8List.fromList([9])), isNull);
  });

  test('şifreleme başarısızsa eski liste silinir', () async {
    await index.write(vault, items);
    api.failProtect = true;
    await index.write(vault, items);
    expect(index.file.existsSync(), isFalse);
    expect(await index.read(vault), isNull);
  });

  test('bozuk dosya okunmaz', () async {
    index.file.writeAsBytesSync([1, 2, 3, 4]);
    expect(await index.read(vault), isNull);
  });
}
