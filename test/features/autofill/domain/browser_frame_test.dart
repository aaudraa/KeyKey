import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/autofill/domain/browser_frame.dart';

/// Eklentinin bildirdiği köken. Tasarım: resources/docs/
/// tarayici-eklentisi.md, "Güvenlik".
void main() {
  test('tarayıcının location.origin biçimi kabul edilir', () {
    final origin = WebOrigin.parse('https://giris.github.com:8443')!;
    expect(origin.host, 'giris.github.com');
    expect(origin.port, 8443);
    expect(origin.serialized, 'https://giris.github.com:8443');
    expect(origin.isSecure, isTrue);
    expect(
      WebOrigin.parse('https://xn--gzel-0ra.example')?.host,
      'xn--gzel-0ra.example',
    );
  });

  test('yerel makine http ile de güvenli sayılır, başka http sayılmaz', () {
    expect(WebOrigin.parse('http://localhost:8080')!.isSecure, isTrue);
    expect(WebOrigin.parse('http://127.0.0.1')!.isSecure, isTrue);
    expect(WebOrigin.parse('http://github.com')!.isSecure, isFalse);
  });

  test('indirgenmiş hâli gelenle aynı olmayan köken reddedilir', () {
    for (final value in [
      // İçerik betiği doldurmadan önce metni birebir karşılaştırır; bunlar
      // indirgenince başka bir metne dönerdi ve hiçbir şey dolmazdı.
      'https://example.com.',
      'https://GitHub.com',
      'http://[::1]:8080',
      'https://güzel.example',
    ]) {
      expect(WebOrigin.parse(value), isNull, reason: value);
    }
  });

  test('yol, sorgu, kullanıcı bilgisi ve başka şemalar reddedilir', () {
    for (final value in [
      'https://github.com/login',
      'https://github.com?x=1',
      'https://github.com#a',
      'https://kullanici@github.com',
      'javascript:alert(1)',
      'file:///C:/',
      'moz-extension://abc',
      'null',
      '',
      42,
      null,
    ]) {
      expect(WebOrigin.parse(value), isNull, reason: '$value');
    }
  });
}
