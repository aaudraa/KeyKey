import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/features/backup/presentation/backup_reminder_banner.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Ana sayfa: son kullanılanlar, favoriler ve kasa sağlığı (tasarım
/// belgesi, "Ana sayfa"). Gövde Görev 9'da kurulur.
class HomeScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return KkScaffold(
      glow: KkGlass.of(context).glow,
      appBar: kkRootAppBar(context, title: l10n.navHome),
      // Yedek hatırlatması parolalar listesinden buraya taşındı; Ana
      // sayfanın geri kalanı Görev 9'da.
      body: ListView(children: const [BackupReminderBanner()]),
    );
  }
}
