import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/autofill/data/never_save_sites.dart';

import '../../../support/fake_desktop_api.dart';

/// "Bu sitede sorma" listesi (Faz 9). Tasarım: resources/docs/
/// sifre-kaydetme.md, "KeyKey (Dart)".
void main() {
  late Directory dir;
  late FakeDesktopApi api;
  late NeverSaveSites sites;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sorma');
    addTearDown(() => dir.deleteSync(recursive: true));
    api = FakeDesktopApi();
    sites = NeverSaveSites(File('${dir.path}/sorulmayacak.bin'), api);
  });

  test('dosya yokken boş küme', () async {
    expect(await sites.read(), isEmpty);
  });

  test('eklenen siteler okunur, silinen gider', () async {
    await sites.add('github.com');
    await sites.add('steampowered.com');
    await sites.add('github.com');
    expect(await sites.read(), {'github.com', 'steampowered.com'});
    await sites.remove('github.com');
    expect(await sites.read(), {'steampowered.com'});
  });

  test('dosya düz metin değil (DPAPI ile)', () async {
    await sites.add('github.com');
    final bytes = File('${dir.path}/sorulmayacak.bin').readAsBytesSync();
    expect(
      utf8.decode(bytes, allowMalformed: true),
      isNot(contains('"github.com"')),
    );
  });

  test('açılamayan ya da bozuk dosya boş küme', () async {
    File('${dir.path}/sorulmayacak.bin').writeAsBytesSync([1, 2, 3]);
    expect(await sites.read(), isEmpty);
  });

  test('şifreleme başarısızsa eklenmez, eski liste kalır', () async {
    await sites.add('github.com');
    api.failProtect = true;
    await sites.add('steampowered.com');
    expect(await sites.read(), {'github.com'});
  });
}
