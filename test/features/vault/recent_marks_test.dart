import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/ui/kk_card.dart';
import 'package:keykey/features/authenticator/data/otp_content.dart';
import 'package:keykey/features/authenticator/data/otp_parameters.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/application/recent_records.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';
import '../../support/kasa_nav.dart';

/// Ayrıntı açılınca, kopyalayınca ya da 2FA kodu alınınca kayıt son
/// kullanılanların başına gelir.
void main() {
  late SodiumSumo sodium;
  late FakeVaultService service;

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() => service = FakeVaultService(sodium));

  RecentRecords recents(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
          .read(recentRecordsProvider);

  List<int> vaultIds(WidgetTester tester) => [
    for (final use in recents(tester).vault) use.id[15],
  ];

  /// 2FA sayaç halkaları durmadan çizildiği için pumpAndSettle bitmez.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  final logins = [
    FakeLoginRepository.item(
      const LoginContent(name: 'Posta', password: 'posta-parolasi'),
      id: 1,
    ),
    FakeLoginRepository.item(
      const LoginContent(name: 'Banka', password: 'banka-parolasi'),
      id: 2,
    ),
  ];

  testWidgets('listeden parola kopyalanınca kayıt başa gelir', (tester) async {
    final store = FakeRecentRecordsStore();
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      logins: FakeLoginRepository(items: [...logins]),
      clipboard: RecordingClipboard(),
      recents: store,
    );
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(KkCard, 'Banka'),
        matching: find.byTooltip('Parolayı kopyala'),
      ),
    );
    await tester.pumpAndSettle();
    expect(vaultIds(tester), [2]);
    expect(store.saved.vault.single.id[15], 2);
  });

  testWidgets('parola ayrıntısı açılınca kayıt başa gelir', (tester) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      logins: FakeLoginRepository(items: [...logins]),
    );
    await tester.tap(find.text('Posta'));
    await tester.pumpAndSettle();
    expect(vaultIds(tester), [1]);
  });

  testWidgets('kart numarası kopyalanınca, not açılınca başa gelir', (
    tester,
  ) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      cards: FakeRecordRepository<CardContent>(
        items: [
          FakeRecordRepository.item(
            CardContent(name: 'Maaş kartı', number: '4111111111111111'),
            id: 5,
          ),
        ],
      ),
      notes: FakeRecordRepository<NoteContent>(
        items: [
          FakeRecordRepository.item(
            NoteContent(name: 'Wi-Fi', text: 'ev-agi'),
            id: 6,
          ),
        ],
      ),
      clipboard: RecordingClipboard(),
    );
    await openKasaList(tester, 'Kartlar');
    await tester.tap(find.byTooltip('Kart numarasını kopyala'));
    await tester.pumpAndSettle();
    expect(vaultIds(tester), [5]);

    await openKasaList(tester, 'Notlar');
    await tester.tap(find.text('Wi-Fi'));
    await tester.pumpAndSettle();
    expect(vaultIds(tester), [6, 5]);
  });

  group('2FA', () {
    late DateTime now;
    setUp(() => now = DateTime.fromMillisecondsSinceEpoch(30000, isUtc: true));
    OtpContent totp(String issuer) => OtpContent(
      parameters: OtpParameters.totp(secret: utf8.encode('$issuer-anahtar')),
      issuer: issuer,
    );

    testWidgets('2FA sekmesinde kod kopyalanınca hesap başa gelir', (
      tester,
    ) async {
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        otps: FakeOtpRepository(
          items: [
            FakeOtpRepository.item(totp('GitLab'), id: 3),
            FakeOtpRepository.item(totp('Steam'), id: 4),
          ],
        ),
        clock: () => now,
        clipboard: RecordingClipboard(),
      );
      await tester.tap(find.byIcon(Icons.shield_outlined));
      await settle(tester);
      await tester.tap(find.text('Steam'));
      await settle(tester);
      expect([for (final use in recents(tester).otps) use.id[15]], [4]);
      expect(recents(tester).vault, isEmpty);
    });

    testWidgets('kayda bağlı kod kopyalanınca kayıt ve hesap başa gelir', (
      tester,
    ) async {
      final login = FakeLoginRepository.item(
        const LoginContent(name: 'GitHub'),
        id: 7,
      );
      await pumpKeyKey(
        tester,
        status: VaultOpen(service.newSession()),
        service: service,
        logins: FakeLoginRepository(items: [login]),
        otps: FakeOtpRepository(
          items: [
            FakeOtpRepository.item(
              totp('GitHub').copyWith(loginId: login.id),
              id: 8,
            ),
          ],
        ),
        clock: () => now,
        clipboard: RecordingClipboard(),
      );
      await tester.tap(find.text('GitHub'));
      await settle(tester);
      expect(vaultIds(tester), [7]);
      expect(recents(tester).otps, isEmpty);

      final copiedAt = now.add(const Duration(seconds: 5));
      now = copiedAt;
      await tester.tap(find.byTooltip('Kopyala: 2FA kodu'));
      await settle(tester);
      expect([for (final use in recents(tester).otps) use.id[15]], [8]);
      expect(recents(tester).vault.single.usedAt, copiedAt);
    });
  });
}
