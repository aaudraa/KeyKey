import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:keykey/features/vault/presentation/vault_search_results.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Kasa aramasının türlere göre gruplu sonuçları (tasarım belgesi, "Arama").
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() => service = FakeVaultService(sodium));

  Future<void> search(WidgetTester tester, String query) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      location: AppRoutes.vault,
      logins: FakeLoginRepository(
        items: [
          FakeLoginRepository.item(
            const LoginContent(
              name: 'İş postası',
              username: 'furkan',
              password: 'gizli-kelime',
            ),
            id: 1,
          ),
          FakeLoginRepository.item(
            LoginContent(name: 'İş eski', trashedAt: DateTime.utc(2026, 12)),
            id: 2,
          ),
        ],
      ),
      cards: FakeRecordRepository<CardContent>(
        items: [
          FakeRecordRepository.item(
            CardContent(name: 'İş kartı', number: '4111111111111111'),
            id: 3,
          ),
        ],
      ),
      notes: FakeRecordRepository<NoteContent>(
        items: [
          FakeRecordRepository.item(
            NoteContent(name: 'İş notu', text: 'gizli-kelime'),
            id: 4,
          ),
        ],
      ),
    );
    await tester.enterText(find.byType(TextField), query);
    await tester.pumpAndSettle();
  }

  Finder inResults(Finder finder) =>
      find.descendant(of: find.byType(VaultSearchResults), matching: finder);

  testWidgets('türlere göre başlıklı gruplar: Parolalar, Kartlar, Notlar', (
    tester,
  ) async {
    await search(tester, 'is');
    final headers = [
      for (final title in ['Parolalar', 'Kartlar', 'Notlar'])
        tester.getTopLeft(inResults(find.text(title))).dy,
    ];
    expect(headers, orderedEquals([...headers]..sort()));
    expect(inResults(find.text('İş postası')), findsOneWidget);
    expect(inResults(find.text('İş kartı')), findsOneWidget);
    expect(inResults(find.text('İş notu')), findsOneWidget);
    // Çöp kutusundaki kayıt aranmaz.
    expect(inResults(find.text('İş eski')), findsNothing);
  });

  testWidgets('kullanıcı adında arar, eşleşmeyen tür başlığı yok', (
    tester,
  ) async {
    await search(tester, 'FURKAN');
    expect(inResults(find.text('İş postası')), findsOneWidget);
    expect(inResults(find.text('Kartlar')), findsNothing);
    expect(inResults(find.text('Notlar')), findsNothing);
  });

  testWidgets('parola ve not metni aranmaz; sonuç yoksa söylenir', (
    tester,
  ) async {
    await search(tester, 'gizli-kelime');
    expect(inResults(find.text('Eşleşen kayıt yok.')), findsOneWidget);
    expect(inResults(find.text('İş postası')), findsNothing);
  });
}
