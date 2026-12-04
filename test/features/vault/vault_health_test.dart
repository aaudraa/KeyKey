import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/features/vault/application/password_report.dart';
import 'package:keykey/features/vault/application/vault_health.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';

import '../../support/fake_vault_service.dart';

const _strong = 'Gu9!kLm2#qWe7zXr';

LoginItem _login(int id, String password, {bool trashed = false}) =>
    FakeLoginRepository.item(
      LoginContent(
        name: 'Kayıt $id',
        password: password,
        trashedAt: trashed ? DateTime.utc(2026, 12) : null,
      ),
      id: id,
    );

VaultHealth? _health(List<LoginItem> items) =>
    vaultHealthOf(items, PasswordReport.fromLogins(items));

void main() {
  test('parola yoksa sağlık yok; boş parola ve çöp sayılmaz', () {
    expect(_health([]), isNull);
    expect(_health([_login(1, ''), _login(2, _strong, trashed: true)]), isNull);
  });

  test('10 parola, 2 zayıf, 2 kayıt aynı parola: 60, orta', () {
    final items = [
      _login(1, '123'),
      _login(2, 'abc'),
      _login(3, 'Ortak-Parola-2026!x'),
      _login(4, 'Ortak-Parola-2026!x'),
      for (var i = 5; i <= 10; i++) _login(i, '$_strong$i'),
    ];
    final health = _health(items)!;
    expect(health.total, 10);
    expect(health.weak, 2);
    expect(health.reused, 2);
    expect(health.score, 60);
    expect(health.tone, KkTone.warn);
  });

  test('hem zayıf hem tekrar eden kayıt bir kez sayılır', () {
    final health = _health([
      _login(1, '123'),
      _login(2, '123'),
      _login(3, _strong),
      _login(4, '${_strong}x'),
    ])!;
    expect(health.weak, 2);
    expect(health.reused, 2);
    expect(health.score, 50);
  });

  test('eşikler: 80 iyi, 50 orta, altı kötü', () {
    expect(
      const VaultHealth(total: 10, weak: 2, reused: 0, score: 80).tone,
      KkTone.good,
    );
    expect(
      const VaultHealth(total: 10, weak: 0, reused: 0, score: 79).tone,
      KkTone.warn,
    );
    expect(
      const VaultHealth(total: 10, weak: 0, reused: 0, score: 50).tone,
      KkTone.warn,
    );
    expect(
      const VaultHealth(total: 10, weak: 0, reused: 0, score: 49).tone,
      KkTone.bad,
    );
  });

  test('puan yuvarlanır', () {
    // 3 parola, 1 sorunlu: 66.67 → 67.
    final health = _health([
      _login(1, '123'),
      _login(2, _strong),
      _login(3, '${_strong}y'),
    ])!;
    expect(health.score, 67);
  });
}
