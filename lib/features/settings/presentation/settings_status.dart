import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/sync/application/sync_controller.dart';
import 'package:keykey/features/sync/presentation/sync_screen.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Ayarların durum kartında yazanlar: kasanın sağlığı değil, yedeğin ve
/// senkronun durumu (tasarım belgesi, "Ayarlar"). Sağlık ana sayfadadır.
final class SettingsStatus {
  const new({
    required this.tone,
    required this.icon,
    required this.title,
    required this.syncLine,
    required this.backupLine,
  });

  final KkTone tone;
  final IconData icon;
  final String title;

  /// "Google Drive ile eşit · 2 dakika önce", "Senkron kapalı" ya da hata.
  final String syncLine;

  /// "Son yedek 3 gün önce"; hiç yedek yoksa neden gerektiği.
  final String backupLine;
}

/// Hata varsa başlık onu söyler (önce otomatik yedek, sonra senkron); yoksa
/// yedeğin olup olmadığını. Hata ya da yedeksizlikte kart dikkat rengindedir.
SettingsStatus settingsStatusOf(
  AppLocalizations l10n, {
  required DateTime? lastBackup,
  required bool autoBackupFailed,
  required SyncSettings? sync,
  required SyncStatus syncStatus,
  required DateTime now,
}) {
  final drive = sync is DriveSyncSettings;
  final syncError = sync == null
      ? null
      : syncStatusError(l10n, syncStatus, drive: drive);

  final String syncLine;
  if (sync == null) {
    syncLine = l10n.statusSyncOff;
  } else if (syncError != null) {
    syncLine = syncError;
  } else {
    final provider = drive ? l10n.syncDriveOption : 'WebDAV';
    final last = syncStatus.lastSyncAt ?? sync.lastSyncAt;
    syncLine = last == null
        ? l10n.statusSyncNever(provider)
        : l10n.statusSyncOn(provider, syncAgo(l10n, last, now));
  }

  final String backupLine;
  if (lastBackup == null) {
    backupLine = l10n.statusBackupWhy;
  } else {
    final days = backupDaysSince(lastBackup, now);
    backupLine = days == 0
        ? l10n.backupStatusToday
        : l10n.backupStatusDays(days);
  }

  final (title, icon) = autoBackupFailed
      ? (l10n.backupCardAutoFailed, Icons.error_outline_rounded)
      : syncError != null
      ? (l10n.statusSyncFailed, Icons.sync_problem_rounded)
      : lastBackup == null
      ? (l10n.statusNoBackup, Icons.cloud_off_rounded)
      : (l10n.statusBackedUp, Icons.cloud_done_rounded);
  final fine = !autoBackupFailed && syncError == null && lastBackup != null;
  return SettingsStatus(
    tone: fine ? KkTone.good : KkTone.warn,
    icon: icon,
    title: title,
    syncLine: syncLine,
    backupLine: backupLine,
  );
}

/// Son yedekten bu yana geçen takvim günü. Saat dilimi kayması ve yaz saati
/// sonucu değiştirmesin diye günler UTC tarih olarak sayılır.
int backupDaysSince(DateTime last, DateTime now) {
  DateTime day(DateTime t) {
    final local = t.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  final days = day(now).difference(day(last)).inDays;
  return days < 0 ? 0 : days;
}
