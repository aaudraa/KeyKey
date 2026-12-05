import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/core/network/sync_transport.dart';
import 'package:keykey/features/backup/presentation/backup_status_card.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/settings/presentation/settings_status.dart';
import 'package:keykey/features/sync/application/sync_controller.dart';
import 'package:keykey/l10n/generated/app_localizations_tr.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../support/fake_vault_service.dart';

/// Ayarların durum kartı: yedeğin ve senkronun durumu (tasarım belgesi,
/// "Ayarlar").
void main() {
  final tr = AppLocalizationsTr();
  final now = DateTime.utc(2026, 12, 5, 12);

  SettingsStatus status({
    DateTime? lastBackup,
    bool autoFailed = false,
    SyncSettings? sync,
    SyncStatus syncStatus = const SyncStatus(),
  }) => settingsStatusOf(
    tr,
    lastBackup: lastBackup,
    autoBackupFailed: autoFailed,
    sync: sync,
    syncStatus: syncStatus,
    now: now,
  );

  test('hiç yedek yok: dikkat, neden gerektiği yazar', () {
    final s = status();
    expect(s.title, 'Henüz yedek almadın');
    expect(s.tone, KkTone.warn);
    expect(s.syncLine, 'Senkron kapalı');
    expect(s.backupLine, contains('yedek'));
    expect(s.backupLine, isNot(startsWith('Son yedek')));
  });

  test('yedek var, senkron kapalı: iyi', () {
    final s = status(lastBackup: now.subtract(const Duration(days: 3)));
    expect(s.title, 'Kasan yedekli');
    expect(s.tone, KkTone.good);
    expect(s.backupLine, 'Son yedek 3 gün önce');
    expect(s.syncLine, 'Senkron kapalı');
  });

  test('Google Drive ile eşit: ne zaman', () {
    final s = status(
      lastBackup: now,
      sync: DriveSyncSettings(
        account: 'furkan@example.com',
        lastSyncAt: now.subtract(const Duration(minutes: 2)),
      ),
      syncStatus: const SyncStatus(enabled: true),
    );
    expect(s.syncLine, 'Google Drive ile eşit · 2 dakika önce');
    expect(s.backupLine, 'Son yedek bugün');
  });

  test('WebDAV, henüz eşitlenmedi', () {
    final s = status(
      lastBackup: now,
      sync: WebDavSyncSettings(
        folder: Uri.parse('https://bulut.example/keykey/'),
        username: 'keykey',
        appPassword: 'p',
      ),
      syncStatus: const SyncStatus(enabled: true),
    );
    expect(s.syncLine, 'WebDAV · henüz eşitlenmedi');
  });

  test('senkron hata verdi: başlık hatayı söyler, satırda nedeni', () {
    final s = status(
      lastBackup: now,
      sync: DriveSyncSettings(account: 'furkan@example.com'),
      syncStatus: const SyncStatus(
        enabled: true,
        failure: SyncFailureKind.offline,
      ),
    );
    expect(s.title, 'Senkron hata verdi');
    expect(s.tone, KkTone.warn);
    expect(s.syncLine, tr.syncErrorDriveOffline);
  });

  test('otomatik yedek yazılamadı: başlık bunu söyler', () {
    final s = status(lastBackup: now, autoFailed: true);
    expect(s.title, 'Otomatik yedek yazılamadı');
    expect(s.tone, KkTone.warn);
  });

  testWidgets('ayarların tepesinde durum kartı, tek Yedekle düğmesi', (
    tester,
  ) async {
    final sodium = await SodiumSumoInit.init();
    final service = FakeVaultService(sodium);
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      location: AppRoutes.settings,
    );
    final card = find.descendant(
      of: find.byType(BackupStatusCard),
      matching: find.byType(KkStatusCard),
    );
    expect(card, findsOneWidget);
    expect(tester.widget<KkStatusCard>(card).tone, KkTone.warn);
    for (final text in ['Henüz yedek almadın', 'Senkron kapalı']) {
      expect(
        find.descendant(of: card, matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }
    // Tek ana düğme; yanında yalnızca açıklama simgesi.
    expect(
      find.descendant(of: card, matching: find.byType(FilledButton)),
      findsOne,
    );
    expect(
      find.descendant(of: card, matching: find.byType(TextButton)),
      findsNothing,
    );
    expect(find.descendant(of: card, matching: find.text('Yedekle')), findsOne);
  });
}
