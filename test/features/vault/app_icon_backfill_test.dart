import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Proje sahibi (2026-12-04): telefonda bağlanan uygulamaların logoları
/// bilgisayarda gelmiyordu. Ana uygulama açıkken bağlı uygulamanın simgesi
/// kayda eklenir; kayıtla (şifreli) öteki cihazlara gider.
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() => service = FakeVaultService(sodium));

  LoginApp app(String packageName) =>
      LoginApp(packageName: packageName, certsSha256: ['a' * 64]);

  LoginItem item(int id, String name, List<LoginApp> apps) =>
      FakeLoginRepository.item(
        LoginContent(name: name, apps: apps),
        id: id,
      );

  Future<void> pump(
    WidgetTester tester,
    FakeLoginRepository logins,
    FakeAppPackages packages,
  ) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      logins: logins,
      packages: packages,
      location: AppRoutes.home,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('kurulu uygulamanın simgesi kayda eklenir, zaman 1 ms ilerler', (
    tester,
  ) async {
    final github = item(1, 'GitHub', [app('com.github.android')]);
    final logins = FakeLoginRepository(items: [github]);
    await pump(
      tester,
      logins,
      FakeAppPackages(installed: {'com.github.android'}),
    );
    final saved = logins.items.single;
    expect(saved.content.apps.single.icon, fakeIconPng);
    expect(
      saved.updatedAt,
      github.updatedAt.add(const Duration(milliseconds: 1)),
    );
  });

  testWidgets('kurulu olmayan uygulama bir kez sorulur, kayda dokunulmaz', (
    tester,
  ) async {
    final logins = FakeLoginRepository(
      items: [
        item(1, 'Eski oyun', [app('com.eski.oyun')]),
        item(2, 'Eski oyun 2', [app('com.eski.oyun')]),
      ],
    );
    final packages = FakeAppPackages();
    await pump(tester, logins, packages);
    expect(packages.recordIconCalls, ['com.eski.oyun']);
    expect(logins.attachedIcons, 0);
  });

  testWidgets('simgesi olan ve uygulamasız kayıtlar için sorulmaz', (
    tester,
  ) async {
    final logins = FakeLoginRepository(
      items: [
        item(1, 'GitHub', [app('com.github.android').withIcon(fakeIconPng)]),
        item(2, 'Site', const []),
      ],
    );
    final packages = FakeAppPackages(installed: {'com.github.android'});
    await pump(tester, logins, packages);
    expect(packages.recordIconCalls, isEmpty);
    expect(logins.attachedIcons, 0);
  });

  // Son inceleme: çöp kutusundaki kayda yazmak gereksiz, 1 ms'lik ilerleme
  // başka cihazın kalıcı silmesini de yenebilir.
  testWidgets('çöp kutusundaki kayda simge eklenmez', (tester) async {
    final trashed = FakeLoginRepository.item(
      LoginContent(
        name: 'GitHub',
        apps: [app('com.github.android')],
        trashedAt: DateTime.utc(2026, 12),
      ),
      id: 1,
    );
    final logins = FakeLoginRepository(items: [trashed]);
    await pump(
      tester,
      logins,
      FakeAppPackages(installed: {'com.github.android'}),
    );
    expect(logins.attachedIcons, 0);
  });

  testWidgets('aynı uygulamaya bağlı iki kayıt da simgeyi alır', (
    tester,
  ) async {
    final logins = FakeLoginRepository(
      items: [
        item(1, 'İş', [app('com.github.android')]),
        item(2, 'Kişisel', [app('com.github.android')]),
      ],
    );
    final packages = FakeAppPackages(installed: {'com.github.android'});
    await pump(tester, logins, packages);
    expect(packages.recordIconCalls, ['com.github.android']);
    expect(
      [for (final item in logins.items) item.content.apps.single.icon],
      [fakeIconPng, fakeIconPng],
    );
  });
}
