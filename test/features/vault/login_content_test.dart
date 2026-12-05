import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_passkey.dart';

/// Sınamalar için 64 haneli geçerli bir imza özeti.
String digest(int seed) => seed.toRadixString(16).padLeft(64, '0');

const fixtureDigest =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

void main() {
  final full = LoginContent(
    name: 'Örnek Şifre',
    username: 'kullanici@example.com',
    password: 'gizli-değer',
    urls: const ['https://example.com', 'https://giris.example.com'],
    apps: [
      LoginApp(packageName: 'com.example.app', certsSha256: [digest(1)]),
      LoginApp(
        packageName: 'tr.com.banka.mobil',
        certsSha256: [digest(2), digest(3)],
      ),
    ],
    notes: 'Bir not',
    customFields: const [
      LoginCustomField(name: 'PIN', value: '1234', hidden: true),
      LoginCustomField(name: 'Şehir', value: 'İzmir'),
    ],
    favorite: true,
    folder: 'İş',
    trashedAt: DateTime.utc(2026, 11, 5, 12),
    passwordHistory: [
      PasswordHistoryEntry(
        password: 'eski-değer',
        changedAt: DateTime.utc(2026, 11, 2),
      ),
    ],
  );

  Map<String, Object?> json(LoginContent content) =>
      jsonDecode(utf8.decode(content.toJsonBytes())) as Map<String, Object?>;

  Uint8List bytes(Map<String, Object?> map) =>
      Uint8List.fromList(utf8.encode(jsonEncode(map)));

  void expectSame(LoginContent actual, LoginContent expected) {
    expect(actual.name, expected.name);
    expect(actual.username, expected.username);
    expect(actual.password, expected.password);
    expect(actual.urls, expected.urls);
    expect(actual.apps, expected.apps);
    expect(actual.notes, expected.notes);
    expect(actual.customFields, expected.customFields);
    expect(actual.favorite, expected.favorite);
    expect(actual.folder, expected.folder);
    expect(actual.trashedAt, expected.trashedAt);
    expect(actual.passwordHistory, expected.passwordHistory);
    expect(actual.passkeys, expected.passkeys);
  }

  group('biçim', () {
    test('yazılan aynen okunuyor', () {
      expectSame(LoginContent.fromJsonBytes(full.toJsonBytes()), full);
    });

    test('boş içerik aynen okunuyor', () {
      const empty = LoginContent(name: '');
      expectSame(LoginContent.fromJsonBytes(empty.toJsonBytes()), empty);
    });

    test('sabit örnek dosya açılıyor', () {
      // Bu dosya değişmez: eski kasalar her sürümde açılmalı.
      final fixture = File('test/fixtures/vault/login-v1.json')
          .readAsBytesSync();

      final content = LoginContent.fromJsonBytes(fixture);

      expect(content.name, 'Örnek');
      expect(content.username, 'kullanici@example.com');
      expect(content.password, 'deneme-degeri');
      expect(content.urls, ['https://example.com']);
      expect(content.notes, 'Not');
      expect(content.customFields, [
        const LoginCustomField(name: 'PIN', value: 'deneme', hidden: true),
      ]);
      expect(content.favorite, isTrue);
      expect(content.folder, 'İş');
      expect(content.trashedAt, isNull);
      expect(content.passwordHistory, [
        PasswordHistoryEntry(
          password: 'eski-deger',
          changedAt: DateTime.fromMillisecondsSinceEpoch(
            1730000000000,
            isUtc: true,
          ),
        ),
      ]);
    });
  });

  group('sürüm 3: passkey', () {
    Matcher rejected() => throwsA(isA<InvalidLoginContentException>());

    LoginPasskey passkey({
      int idLength = 16,
      String rpId = 'github.com',
      int handleLength = 32,
    }) => LoginPasskey(
      credentialId: Uint8List(idLength)..[0] = 7,
      rpId: rpId,
      userHandle: Uint8List(handleLength)..[0] = 9,
      userName: 'furkan',
      userDisplayName: 'Furkan',
      privateKey: Uint8List.fromList(List.generate(138, (i) => i)),
      createdAt: DateTime.utc(2026, 11, 24, 10),
    );

    test('passkey yazılıp aynen okunuyor, sürüm 3', () {
      final content = full.copyWith(passkeys: [passkey()]);
      final written = json(content);
      expect(written['version'], 3);
      final first = (written['passkeys']! as List).first as Map;
      expect(first['credentialId'], 'BwAAAAAAAAAAAAAAAAAAAA');
      expect(first['rpId'], 'github.com');
      expectSame(LoginContent.fromJsonBytes(content.toJsonBytes()), content);
    });

    test('sabit sürüm 3 örnek dosyası açılıyor', () {
      // Bu dosya değişmez: eski kasalar her sürümde açılmalı.
      final fixture = File('test/fixtures/vault/login-v3.json')
          .readAsBytesSync();
      final passkey = LoginContent.fromJsonBytes(fixture).passkeys.single;
      expect(passkey.credentialId, List.generate(16, (i) => i + 1));
      expect(passkey.rpId, 'example.com');
      expect(utf8.decode(passkey.userHandle), 'keykey');
      expect(passkey.userName, 'furkan');
      expect(passkey.privateKey, [0, 1, 2]);
      expect(passkey.createdAt.millisecondsSinceEpoch, 1795000000000);
    });

    test('sürüm 2 kayıt boş passkey listesiyle okunuyor', () {
      final fixture = File('test/fixtures/vault/login-v2.json')
          .readAsBytesSync();
      expect(LoginContent.fromJsonBytes(fixture).passkeys, isEmpty);
    });

    test('sürüm 2 kayıtta passkeys alanı olamaz, sürüm 3 kayıtta zorunlu', () {
      final withPasskeys = json(full)..['version'] = 2;
      expect(() => LoginContent.fromJsonBytes(bytes(withPasskeys)), rejected());
      final missing = json(full)..remove('passkeys');
      expect(() => LoginContent.fromJsonBytes(bytes(missing)), rejected());
    });

    test('sınırlar: 20 passkey, 255 baytlık kimlik, 64 baytlık tanıtıcı', () {
      LoginContent read(List<LoginPasskey> list) => LoginContent.fromJsonBytes(
        full.copyWith(passkeys: list).toJsonBytes(),
      );
      expect(read(List.filled(20, passkey())).passkeys, hasLength(20));
      expect(() => read(List.filled(21, passkey())), rejected());
      expect(read([passkey(idLength: 255)]).passkeys, hasLength(1));
      expect(() => passkey(idLength: 256), throwsArgumentError);
      expect(() => passkey(idLength: 0), throwsArgumentError);
      expect(() => passkey(handleLength: 65), throwsArgumentError);
      expect(() => passkey(rpId: 'GitHub.com'), throwsArgumentError);
      expect(() => passkey(rpId: '1.2.3.4'), throwsArgumentError);
      expect(() => passkey(rpId: ''), throwsArgumentError);
    });

    test('bozuk passkey alanı reddediliyor', () {
      final map = json(full.copyWith(passkeys: [passkey()]));
      final entry = (map['passkeys']! as List).first as Map<String, Object?>;
      for (final change in <void Function(Map<String, Object?>)>[
        (e) => e['extra'] = 1,
        (e) => e.remove('userName'),
        (e) => e['credentialId'] = 'geçersiz*',
        (e) => e['privateKey'] = 42,
        (e) => e['rpId'] = 'Kötü site',
      ]) {
        final copy = Map<String, Object?>.of(entry);
        change(copy);
        final broken = Map<String, Object?>.of(map)..['passkeys'] = [copy];
        expect(() => LoginContent.fromJsonBytes(bytes(broken)), rejected());
      }
    });

    test('düzenleme ve yeniden temellendirme passkeyleri korur', () {
      final original = full.copyWith(passkeys: [passkey()]);
      const edited = LoginContent(name: 'Yeni ad', password: 'yeni');
      expect(original.applyEdit(edited, DateTime.utc(2026)).passkeys, [
        passkey(),
      ]);
      final latest = original.copyWith(password: 'başka');
      expect(
        original
            .copyWith(name: 'x')
            .rebase(original: original, latest: latest)
            .passkeys,
        [passkey()],
      );
    });
  });

  group('sürüm 2: bağlı uygulamalar', () {
    Matcher rejected() => throwsA(isA<InvalidLoginContentException>());

    test('sabit sürüm 2 örnek dosyası açılıyor', () {
      // Bu dosya değişmez: eski kasalar her sürümde açılmalı.
      final fixture = File('test/fixtures/vault/login-v2.json')
          .readAsBytesSync();

      final content = LoginContent.fromJsonBytes(fixture);

      expect(content.name, 'Örnek');
      expect(content.apps, [
        LoginApp(
          packageName: 'com.example.app',
          certsSha256: const [fixtureDigest],
        ),
      ]);
    });

    test('sürüm 1 kayıt boş uygulama listesiyle okunuyor', () {
      final fixture = File('test/fixtures/vault/login-v1.json')
          .readAsBytesSync();

      final content = LoginContent.fromJsonBytes(fixture);
      expect(content.apps, isEmpty);

      // Yeniden yazılınca güncel sürüm olur.
      final written = json(content);
      expect(written['version'], LoginContent.currentVersion);
      expect(written['apps'], isEmpty);
    });

    test('sürüm 1 kayıtta apps alanı olamaz', () {
      final map = json(full)..['version'] = 1;
      expect(() => LoginContent.fromJsonBytes(bytes(map)), rejected());
    });

    test('sürüm 2 kayıtta apps alanı zorunlu', () {
      final map = json(full)..remove('apps');
      expect(() => LoginContent.fromJsonBytes(bytes(map)), rejected());
    });

    test('geçersiz uygulama girdileri reddediliyor', () {
      final invalid = <Object?>[
        'com.example.app',
        {'package': 'com.example.app'},
        {'package': 'com.example.app', 'certsSha256': <String>[]},
        {
          'package': 'com.example.app',
          'certsSha256': [digest(1)],
          'fazla': 1,
        },
        {
          'package': 'com.example.app',
          'certsSha256': [digest(1).toUpperCase().replaceAll('0', 'A')],
        },
        {
          'package': 'com.example.app',
          'certsSha256': ['abc'],
        },
        {
          'package': 'tekparca',
          'certsSha256': [digest(1)],
        },
        {
          'package': '1com.example',
          'certsSha256': [digest(1)],
        },
        {
          'package': 'com..example',
          'certsSha256': [digest(1)],
        },
        {
          'package': 'com.example.app',
          'certsSha256': [1],
        },
      ];
      for (final app in invalid) {
        final map = json(full)..['apps'] = [app];
        expect(
          () => LoginContent.fromJsonBytes(bytes(map)),
          rejected(),
          reason: '$app',
        );
      }
    });

    test('LoginApp geçersiz değerle kurulamıyor', () {
      expect(
        () => LoginApp(packageName: 'tekparca', certsSha256: [digest(1)]),
        throwsArgumentError,
      );
      expect(
        () => LoginApp(packageName: 'com.example', certsSha256: const []),
        throwsArgumentError,
      );
      expect(
        () => LoginApp(packageName: 'com.example', certsSha256: const ['AB']),
        throwsArgumentError,
      );
    });

    test('kopyalarken uygulamalar korunuyor ve değiştirilebiliyor', () {
      expect(full.copyWith(name: 'Yeni').apps, full.apps);
      expect(full.copyWith(apps: const []).apps, isEmpty);
    });
  });

  group('katı okuma', () {
    Matcher rejected() => throwsA(isA<InvalidLoginContentException>());

    test('JSON olmayan içerik', () {
      expect(
        () => LoginContent.fromJsonBytes(Uint8List.fromList([1, 2, 3])),
        rejected(),
      );
    });

    test('bilinmeyen sürüm', () {
      final map = json(full)..['version'] = 4;
      expect(() => LoginContent.fromJsonBytes(bytes(map)), rejected());
    });

    test('eksik alanlar', () {
      for (final key in json(full).keys) {
        final map = json(full)..remove(key);
        expect(
          () => LoginContent.fromJsonBytes(bytes(map)),
          rejected(),
          reason: key,
        );
      }
    });

    test('fazla alan', () {
      final map = json(full)..['fazla'] = 1;
      expect(() => LoginContent.fromJsonBytes(bytes(map)), rejected());
    });

    test('yanlış türler', () {
      for (final key in json(full).keys) {
        if (key == 'version') continue;
        final map = json(full)..[key] = {'yanlis': true};
        expect(
          () => LoginContent.fromJsonBytes(bytes(map)),
          rejected(),
          reason: key,
        );
      }
    });

    test('DateTime aralığı dışındaki zaman', () {
      // RangeError değil, içerik hatası olmalı; yoksa liste düşerdi.
      for (final value in [8640000000000001, -8640000000000001]) {
        final map = json(full)..['trashedAt'] = value;
        expect(() => LoginContent.fromJsonBytes(bytes(map)), rejected());
      }
    });

    test('hata mesajında değer yok', () {
      final map = json(full)..['password'] = 12345;
      try {
        LoginContent.fromJsonBytes(bytes(map));
        fail('Hata bekleniyordu');
      } on InvalidLoginContentException catch (error) {
        expect(error.toString(), isNot(contains('12345')));
      }
    });
  });

  group('başka yerden değişen kayda düzenleme', () {
    const original = LoginContent(
      name: 'Posta',
      username: 'ali',
      password: 'eski',
      urls: ['https://posta.example.com'],
      folder: 'Kişisel',
    );
    // Form açıkken doldurma ekranı parolayı güncelledi ve bir uygulama bağladı.
    final latest = original.copyWith(
      password: 'yeni',
      apps: [
        LoginApp(packageName: 'com.example.posta', certsSha256: ['ab' * 32]),
      ],
      favorite: true,
    );

    test('formda değişmeyen alanlar güncel kayıttaki gibi kalıyor', () {
      final edited = original.copyWith(name: 'Posta kutusu');

      final rebased = edited.rebase(original: original, latest: latest);

      expect(rebased.name, 'Posta kutusu');
      expect(rebased.password, 'yeni');
      expect(rebased.apps, latest.apps);
      expect(rebased.favorite, isTrue);
      expect(rebased.folder, 'Kişisel');
    });

    test('formda değişen parola ve klasör kazanıyor', () {
      final edited = original.copyWith(password: 'benim', folder: null);

      final rebased = edited.rebase(original: original, latest: latest);

      expect(rebased.password, 'benim');
      expect(rebased.folder, isNull);
      expect(rebased.apps, latest.apps);
    });
  });

  group('parola geçmişi', () {
    final now = DateTime.utc(2026, 11, 5);
    const original = LoginContent(name: 'A', password: 'eski');

    test('parola değişince eskisi başa ekleniyor', () {
      final edited = original.applyEdit(
        original.copyWith(password: 'yeni'),
        now,
      );

      expect(edited.password, 'yeni');
      expect(edited.passwordHistory, [
        PasswordHistoryEntry(password: 'eski', changedAt: now),
      ]);
    });

    test('parola aynıysa geçmiş değişmiyor', () {
      final edited = original.applyEdit(original.copyWith(name: 'B'), now);

      expect(edited.name, 'B');
      expect(edited.passwordHistory, isEmpty);
    });

    test('boş parola geçmişe yazılmıyor', () {
      const empty = LoginContent(name: 'A');

      final edited = empty.applyEdit(empty.copyWith(password: 'yeni'), now);

      expect(edited.passwordHistory, isEmpty);
    });

    test('en fazla 10 eski parola tutuluyor', () {
      var content = original;
      for (var i = 0; i < 15; i++) {
        content = content.applyEdit(content.copyWith(password: 'p$i'), now);
      }

      expect(content.passwordHistory, hasLength(10));
      expect(content.passwordHistory.first.password, 'p13');
    });

    test('düzenleme formu geçmişi değiştiremiyor', () {
      final withHistory = original.applyEdit(
        original.copyWith(password: 'yeni'),
        now,
      );

      final edited = withHistory.applyEdit(
        withHistory.copyWith(passwordHistory: const []),
        now,
      );

      expect(edited.passwordHistory, withHistory.passwordHistory);
    });
  });

  group('kaybeden parolayı kurtarma', () {
    final old = DateTime.utc(2026);
    final at = DateTime.utc(2026, 11, 20, 9);
    final base = LoginContent(
      name: 'Site',
      password: 'şimdiki',
      passwordHistory: [PasswordHistoryEntry(password: 'eski', changedAt: old)],
    );

    test('parola geçmişin başına giriyor', () {
      final rescued = base.withRescuedPassword('kaybeden', at)!;
      expect(rescued.password, 'şimdiki');
      expect(rescued.passwordHistory, [
        PasswordHistoryEntry(password: 'kaybeden', changedAt: at),
        PasswordHistoryEntry(password: 'eski', changedAt: old),
      ]);
      expect(rescued.name, 'Site');
    });

    test('boş, şimdiki ya da geçmişteki parola kurtarılmıyor', () {
      expect(base.withRescuedPassword('', at), isNull);
      expect(base.withRescuedPassword('şimdiki', at), isNull);
      expect(base.withRescuedPassword('eski', at), isNull);
    });

    test('geçmiş en çok 10 kayıt kalıyor', () {
      final full = base.copyWith(
        passwordHistory: [
          for (var i = 0; i < LoginContent.maxPasswordHistory; i++)
            PasswordHistoryEntry(password: 'p$i', changedAt: old),
        ],
      );
      final rescued = full.withRescuedPassword('kaybeden', at)!;
      expect(
        rescued.passwordHistory,
        hasLength(LoginContent.maxPasswordHistory),
      );
      expect(rescued.passwordHistory.first.password, 'kaybeden');
      expect(rescued.passwordHistory.last.password, 'p8');
    });
  });

  group('değiştirme', () {
    test('verilmeyen klasör ve çöp bilgisi korunuyor', () {
      final copy = full.copyWith(name: 'Yeni');

      expect(copy.folder, 'İş');
      expect(copy.trashedAt, full.trashedAt);
    });

    test('null verilince temizleniyor', () {
      final copy = full.copyWith(folder: null, trashedAt: null);

      expect(copy.folder, isNull);
      expect(copy.isTrashed, isFalse);
    });
  });

  // Bağlı uygulamanın simgesi kayıtla (şifreli) taşınır; masaüstünde ve
  // uygulama kaldırılınca da görünür (proje sahibi, 2026-12-04).
  group('uygulama simgesi', () {
    final png = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, //
    ]);
    final webp = Uint8List.fromList([
      ...ascii.encode('RIFF'), 4, 0, 0, 0, ...ascii.encode('WEBP'), 9, //
    ]);

    LoginContent withIcon(Uint8List? icon) => full.copyWith(
      apps: [
        LoginApp(
          packageName: 'com.example.app',
          certsSha256: [digest(1)],
          icon: icon,
        ),
      ],
    );

    test('simgeli kayıt sürüm 4 yazılır ve aynen okunur', () {
      for (final icon in [png, webp]) {
        final content = withIcon(icon);
        final written = json(content);
        expect(written['version'], LoginContent.iconVersion);
        final app = (written['apps']! as List).single as Map;
        expect(app['icon'], base64.encode(icon));
        final read = LoginContent.fromJsonBytes(content.toJsonBytes());
        expect(read.apps.single.icon, icon);
        expectSame(read, content);
      }
    });

    test('simgesiz kayıt sürüm 3 kalır; eski sürümler açabilsin', () {
      final written = json(withIcon(null));
      expect(written['version'], 3);
      expect((written['apps']! as List).single, isNot(contains('icon')));
    });

    test('simge eşitliğe girer', () {
      expect(withIcon(png).apps, isNot(withIcon(null).apps));
      expect(withIcon(png).apps, withIcon(Uint8List.fromList(png)).apps);
    });

    test('sürüm 3 kayıtta simge alanı olamaz', () {
      final map = json(withIcon(png))..['version'] = 3;
      expect(
        () => LoginContent.fromJsonBytes(bytes(map)),
        throwsA(isA<InvalidLoginContentException>()),
      );
    });

    test('sürüm 4 kayıtta simgesiz uygulama da okunur', () {
      final map = json(withIcon(null))..['version'] = 4;
      ((map['apps']! as List).single as Map)['icon'] = null;
      final read = LoginContent.fromJsonBytes(bytes(map));
      expect(read.apps.single.icon, isNull);
    });

    test('PNG ya da WebP olmayan, bozuk ya da çok büyük simge okunamaz', () {
      for (final bad in <Object>[
        base64.encode([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]),
        'base64 değil!',
        base64.encode([...png, ...Uint8List(LoginApp.maxIconBytes)]),
        42,
      ]) {
        final map = json(withIcon(png));
        ((map['apps']! as List).single as Map)['icon'] = bad;
        expect(
          () => LoginContent.fromJsonBytes(bytes(map)),
          throwsA(isA<InvalidLoginContentException>()),
          reason: '$bad',
        );
      }
    });

    test('geçersiz simgeyle LoginApp kurulamaz', () {
      expect(
        () => LoginApp(
          packageName: 'com.example.app',
          certsSha256: [digest(1)],
          icon: Uint8List.fromList([1, 2, 3]),
        ),
        throwsArgumentError,
      );
    });
  });
}
