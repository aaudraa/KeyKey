import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/autofill/domain/browser_frame.dart';
import 'package:keykey/features/autofill/domain/public_suffix_list.dart';
import 'package:keykey/features/autofill/domain/quick_fill_ranking.dart';
import 'package:keykey/features/autofill/domain/quick_fill_target.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';

const pslPath = 'resources/assets/autofill/public_suffix_list.dat';

var _id = 0;
LoginItem login(
  String name, [
  List<String> urls = const [],
  DateTime? trashedAt,
]) => LoginItem(
  id: Uint8List.fromList([_id++]),
  content: LoginContent(
    name: name,
    username: 'u',
    password: 'p',
    urls: urls,
    trashedAt: trashedAt,
  ),
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

List<String> names(Iterable<LoginItem> items) => [
  for (final item in items) item.content.name,
];

void main() {
  late PublicSuffixList psl;

  setUpAll(() {
    psl = PublicSuffixList.parse(File(pslPath).readAsStringSync());
  });

  group('QuickFillTarget', () {
    test('Zen başlığından tarayıcı eki atılır', () {
      const t = QuickFillTarget(
        exeName: 'zen.exe',
        title: 'GitHub giriş — Zen Browser',
        isBrowser: true,
      );
      expect(t.choiceKey, 'zen.exe|github giris');
    });

    test('Firefox ve Chrome ekleri de atılır', () {
      expect(
        const QuickFillTarget(
          exeName: 'firefox.exe',
          title: 'Giriş - Mozilla Firefox',
          isBrowser: true,
        ).choiceKey,
        'firefox.exe|giris',
      );
      expect(
        const QuickFillTarget(
          exeName: 'chrome.exe',
          title: 'Sign in - Google Chrome',
          isBrowser: true,
        ).choiceKey,
        'chrome.exe|sign in',
      );
    });

    test('uygulamada anahtar dosya adıdır', () {
      const t = QuickFillTarget(
        exeName: 'steam.exe',
        title: "Steam'de oturum aç",
        isBrowser: false,
      );
      expect(t.choiceKey, 'steam.exe');
    });

    test('bilinen tarayıcılar', () {
      expect(browserExeNames, contains('zen.exe'));
      expect(browserExeNames, isNot(contains('steam.exe')));
    });
  });

  group('rankLogins', () {
    const steam = QuickFillTarget(
      exeName: 'steam.exe',
      title: "Steam'de oturum aç",
      isBrowser: false,
    );

    test('son seçim en üstte, sonra ad ve alan adı eşleşmesi', () {
      final banka = login('Banka');
      final items = [
        login('Discord'),
        login('Valve', ['https://steampowered.com']),
        banka,
        login('Steam', ['https://store.steampowered.com']),
      ];
      final r = rankLogins(
        target: steam,
        items: items,
        suffixes: psl,
        lastChoiceId: banka.id,
      );
      expect(names(r.suggested), ['Banka', 'Steam']);
      expect(names(r.others), ['Discord', 'Valve']);
    });

    test('alan adının ilk etiketi tarayıcı başlığıyla eşleşir', () {
      const zen = QuickFillTarget(
        exeName: 'zen.exe',
        title: 'Steampowered — Zen Browser',
        isBrowser: true,
      );
      final r = rankLogins(
        target: zen,
        items: [
          login('Valve', ['https://store.steampowered.com/login']),
          login('Discord'),
        ],
        suffixes: psl,
      );
      expect(names(r.suggested), ['Valve']);
    });

    test('Zen eklentisiyle yalnızca adresi eşleşenler, ada bakılmaz', () {
      final target = QuickFillTarget.forFrame(
        BrowserFrame(
          connection: 1,
          tabId: 1,
          frameId: 0,
          origin: WebOrigin.parse('https://gist.github.com')!,
        ),
        QuickFillField.password,
      );
      final r = rankLogins(
        target: target,
        items: [
          login('GitHub', ['https://github.com/login']),
          // Adı benzese de adresi yok ya da başka sitenin: önerilmez.
          login('GitHub yedek'),
          login('Com Bank', ['https://combank.example']),
        ],
        suffixes: psl,
      );
      expect(names(r.suggested), ['GitHub']);
      expect(names(r.others), ['Com Bank', 'GitHub yedek']);
    });

    test('İ/ı farkı eşleşmeyi bozmaz, kısa sözcükler eşleşme üretmez', () {
      const t = QuickFillTarget(
        exeName: 'zen.exe',
        title: 'İNSTAGRAM ac — Zen Browser',
        isBrowser: true,
      );
      final r = rankLogins(
        target: t,
        items: [login('Instagram'), login('ac')],
        suffixes: psl,
      );
      expect(names(r.suggested), ['Instagram']);
      expect(names(r.others), ['ac']);
    });

    test('uygulamada .exe olmadan dosya adı da sözcüktür', () {
      const t = QuickFillTarget(
        exeName: 'discord.exe',
        title: 'Giriş',
        isBrowser: false,
      );
      final r = rankLogins(
        target: t,
        items: [login('Steam'), login('Discord')],
        suffixes: psl,
      );
      expect(names(r.suggested), ['Discord']);
    });

    test('çöp kutusundaki kayıt hiç gelmez', () {
      final r = rankLogins(
        target: steam,
        items: [login('Steam', [], DateTime(2026)), login('Discord')],
        suffixes: psl,
      );
      expect(names(r.suggested), isEmpty);
      expect(names(r.others), ['Discord']);
    });

    test('lastChoiceId kasada yoksa yok sayılır', () {
      final r = rankLogins(
        target: steam,
        items: [login('Discord')],
        suffixes: psl,
        lastChoiceId: Uint8List.fromList([250]),
      );
      expect(names(r.suggested), isEmpty);
      expect(names(r.others), ['Discord']);
    });

    test('çöp kutusundaki son seçim önerilmez', () {
      final old = login('Eski', [], DateTime(2026));
      final r = rankLogins(
        target: steam,
        items: [old],
        suffixes: psl,
        lastChoiceId: old.id,
      );
      expect(r.suggested, isEmpty);
      expect(r.others, isEmpty);
    });
  });
}
