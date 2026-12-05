import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:keykey/features/vault/presentation/favorites_screen.dart';
import 'package:keykey/features/vault/presentation/folder_screen.dart';
import 'package:keykey/features/vault/presentation/login_detail_screen.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Klasör ve favoriler ekranları: türlere göre bölümler.
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() => service = FakeVaultService(sodium));

  Future<void> pumpAt(WidgetTester tester, String location) => pumpKeyKey(
    tester,
    status: VaultOpen(service.newSession()),
    service: service,
    location: location,
    logins: FakeLoginRepository(
      items: [
        FakeLoginRepository.item(
          const LoginContent(name: 'Posta', folder: 'İş', favorite: true),
          id: 1,
        ),
        FakeLoginRepository.item(const LoginContent(name: 'Banka'), id: 2),
      ],
    ),
    notes: FakeRecordRepository<NoteContent>(
      items: [
        FakeRecordRepository.item(
          NoteContent(name: 'Toplantı', folder: 'İş'),
          id: 3,
        ),
        FakeRecordRepository.item(
          NoteContent(name: 'Kilit kodu', favorite: true),
          id: 4,
        ),
      ],
    ),
  );

  testWidgets('klasör ekranı: başlık klasör adı, türlere göre bölümler', (
    tester,
  ) async {
    await pumpAt(tester, AppRoutes.folder('İş'));
    final screen = find.byType(FolderScreen);
    Finder inScreen(Finder finder) =>
        find.descendant(of: screen, matching: finder);
    expect(inScreen(find.text('İş')), findsOneWidget);
    expect(inScreen(find.text('Parolalar')), findsOneWidget);
    expect(inScreen(find.text('Notlar')), findsOneWidget);
    expect(inScreen(find.text('Kartlar')), findsNothing);
    expect(inScreen(find.text('Posta')), findsOneWidget);
    expect(inScreen(find.text('Toplantı')), findsOneWidget);
    expect(inScreen(find.text('Banka')), findsNothing);

    await tester.tap(inScreen(find.text('Posta')));
    await tester.pumpAndSettle();
    expect(find.byType(LoginDetailScreen), findsOneWidget);
  });

  testWidgets('kayıt kalmayan klasör boş görünür', (tester) async {
    await pumpAt(tester, AppRoutes.folder('Yok'));
    expect(
      find.descendant(
        of: find.byType(FolderScreen),
        matching: find.text('Eşleşen kayıt yok.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('favoriler ekranı bütün türlerin favorileri', (tester) async {
    await pumpAt(tester, AppRoutes.favorites);
    final screen = find.byType(FavoritesScreen);
    Finder inScreen(Finder finder) =>
        find.descendant(of: screen, matching: finder);
    expect(inScreen(find.text('Favoriler')), findsOneWidget);
    expect(inScreen(find.text('Posta')), findsOneWidget);
    expect(inScreen(find.text('Kilit kodu')), findsOneWidget);
    expect(inScreen(find.text('Banka')), findsNothing);
  });
}
