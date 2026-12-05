import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_animated_items.dart';
import 'package:keykey/app/ui/kk_empty_state.dart';
import 'package:keykey/app/ui/kk_rolling_text.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/features/authenticator/data/otp_content.dart';
import 'package:keykey/features/authenticator/data/otp_parameters.dart';
import 'package:keykey/features/authenticator/presentation/authenticator_screen.dart';
import 'package:keykey/features/authenticator/presentation/otp_code_tile.dart';
import 'package:keykey/features/authenticator/presentation/otp_ring.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// 2FA ekranı (tasarım belgesi, "2FA" ve "2FA satırı").
void main() {
  // RFC 4226 Ek D anahtarı: 30. saniyede (sayaç 1) kod 287082.
  final rfcSecret = ascii.encode('12345678901234567890');
  final now = DateTime.fromMillisecondsSinceEpoch(30000, isUtc: true);

  late SodiumSumo sodium;
  late FakeVaultService service;
  late RecordingClipboard clipboard;

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() {
    service = FakeVaultService(sodium);
    clipboard = RecordingClipboard();
  });

  FakeOtpRepository accounts({int unreadable = 0}) => FakeOtpRepository(
    items: [
      FakeOtpRepository.item(
        OtpContent(
          parameters: OtpParameters.totp(secret: rfcSecret),
          issuer: 'GitHub',
          account: 'furkan',
        ),
        id: 1,
      ),
      FakeOtpRepository.item(
        OtpContent(
          parameters: OtpParameters.totp(secret: utf8.encode('posta-anahtar')),
          issuer: 'Posta',
        ),
        id: 2,
      ),
    ],
    unreadableCount: unreadable,
  );

  Future<void> open(
    WidgetTester tester, {
    FakeOtpRepository? otps,
    AppSettings settings = AppSettings.defaults,
  }) async {
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      location: AppRoutes.authenticator,
      otps: otps ?? accounts(),
      settings: FakeSettingsRepository(settings),
      clipboard: clipboard,
      clock: () => now,
      settle: false,
    );
    await settle(tester);
  }

  Finder inScreen(Finder finder) =>
      find.descendant(of: find.byType(AuthenticatorScreen), matching: finder);

  testWidgets('satır 72; kod 26/700, eşit genişlikli rakamlar, üçlü grup', (
    tester,
  ) async {
    await open(tester);
    final row = inScreen(find.byType(OtpCodeTile)).first;
    expect(tester.getSize(row).height, OtpCodeTile.height);
    final code = tester.widget<KkRollingText>(
      find.descendant(of: row, matching: find.byType(KkRollingText)),
    );
    expect(code.text, '287 082');
    expect(code.style?.fontSize, 26);
    expect(code.style?.fontWeight, FontWeight.w700);
    expect(
      code.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(
      tester.getSize(find.descendant(of: row, matching: find.byType(OtpRing))),
      const Size.square(36),
    );
  });

  testWidgets('satırlar tek grup kutusunda; altında dokun ipucu', (
    tester,
  ) async {
    await open(tester);
    expect(inScreen(find.byKey(KkItemsView.groupKey)), findsOneWidget);
    expect(inScreen(find.text('Koda dokun, kopyalansın.')), findsOneWidget);
  });

  testWidgets('hesap yokken simgeli boş durum ve aktarma kısayolu', (
    tester,
  ) async {
    await open(tester, otps: FakeOtpRepository());

    final empty = inScreen(find.byType(KkEmptyState));
    expect(empty, findsOneWidget);
    expect(
      find.descendant(of: empty, matching: find.text('Henüz 2FA hesabı yok')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: empty,
        matching: find.text('İlkini kurmak için alttaki + düğmesine dokun.'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: empty,
        matching: find.text('Başka uygulamadan aktar'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('dokununca kopyalar ve son kullanılan 2FA olur', (tester) async {
    await open(tester);
    await tester.tap(inScreen(find.text('287 082')));
    await settle(tester);
    expect(clipboard.copied, ['287082']);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AuthenticatorScreen)),
    );
    final recents = container.read(recentRecordsProvider);
    expect(recents.otps.map((use) => use.id[15]), [1]);
    expect(recents.vault, isEmpty);
  });

  testWidgets('ek onay açıkken kodların yerinde durum kartı', (tester) async {
    await open(
      tester,
      settings: AppSettings.defaults.copyWith(otpRequireAuth: true),
    );
    final card = inScreen(find.byType(KkStatusCard));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('Kodlar gizli')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.widgetWithText(FilledButton, 'Kodları göster'),
      ),
      findsOneWidget,
    );
    expect(inScreen(find.byType(OtpCodeTile)), findsNothing);
  });

  testWidgets('okunamayan hesap kötü tonda kartta, listenin üstünde', (
    tester,
  ) async {
    await open(tester, otps: accounts(unreadable: 2));
    final card = inScreen(find.byType(KkStatusCard));
    expect(tester.widget<KkStatusCard>(card).tone, KkTone.bad);
    expect(
      find.descendant(of: card, matching: find.textContaining('2 kayıt')),
      findsOneWidget,
    );
    expect(
      tester.getRect(card).bottom,
      lessThanOrEqualTo(
        tester.getRect(inScreen(find.byType(OtpCodeTile)).first).top,
      ),
    );
  });
}

/// 2FA halkaları durmadan çizildiğinden pumpAndSettle bitmez.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
