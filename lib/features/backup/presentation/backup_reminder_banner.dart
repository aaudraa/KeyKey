import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/backup/application/backup_reminder.dart';
import 'package:keykey/features/backup/application/backup_service.dart';
import 'package:keykey/features/backup/presentation/backup_section.dart';
import 'package:keykey/features/settings/application/settings_controller.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Ana sayfada, gerekiyorsa yedek almayı hatırlatır.
///
/// Bildirim değildir; yalnızca uygulama açıkken görünür.
class BackupReminderBanner extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<BackupReminderBanner> createState() =>
      _BackupReminderBannerState();
}

class _BackupReminderBannerState extends ConsumerState<BackupReminderBanner> {
  bool _busy = false;

  Future<void> _backUp() async {
    setState(() => _busy = true);
    try {
      await backUpVault(context, ref);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _later() async {
    final now = ref.read(backupClockProvider)();
    try {
      await ref
          .read(settingsControllerProvider.notifier)
          .snoozeBackupReminder(now.add(BackupReminderRule.snooze));
    } on VaultLockedException {
      // Kasa kilitlendi; hatırlatma bir sonraki açılışta yine çıkar.
    }
  }

  @override
  Widget build(BuildContext context) {
    final reminder = ref.watch(backupReminderProvider).value;
    if (reminder == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    // Dikkat renginde durum kartı: "Yedek al" ana düğme, kapatma "Sonra"
    // (tasarım belgesi, "Ana sayfa"). Kurallar değişmedi.
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: KkStatusCard(
        tone: KkTone.warn,
        icon: Icons.backup_outlined,
        title: l10n.backupReminderTitle,
        subtitle: switch (reminder) {
          BackupReminder.never => l10n.backupReminderNever,
          BackupReminder.stale => l10n.backupReminderStale,
        },
        action: FilledButton(
          onPressed: _busy ? null : () => unawaited(_backUp()),
          child: Text(l10n.backupCreate),
        ),
        onClose: _busy ? null : () => unawaited(_later()),
        closeLabel: l10n.backupReminderLater,
      ),
    );
  }
}
