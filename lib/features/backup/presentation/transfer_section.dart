import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/features/authenticator/presentation/scanned_code_handler.dart';
import 'package:keykey/features/backup/presentation/login_import_screen.dart';
import 'package:keykey/features/backup/presentation/plaintext_export.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Ayarlardaki "İçe ve dışa aktar" grubu: parolaları ve 2FA hesaplarını içe
/// aktarma, şifresiz dışa aktarma.
class TransferSection extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    const chevron = Icon(Icons.chevron_right_rounded);
    return KkSection(
      title: l10n.settingsGroupTransfer,
      children: [
        ListTile(
          leading: const KkIconBox(icon: Icons.input_rounded),
          title: Text(l10n.loginImportTitle),
          subtitle: KkRowSubtitle(l10n.loginImportHelp),
          trailing: chevron,
          onTap: () => unawaited(pickLoginExport(context, ref)),
        ),
        ListTile(
          leading: const KkIconBox(icon: Icons.phonelink_lock_rounded),
          title: Text(l10n.otpImportSettingsTitle),
          subtitle: KkRowSubtitle(l10n.otpImportSettingsHelp),
          trailing: chevron,
          onTap: () => unawaited(importFromFile(context, ref)),
        ),
        ListTile(
          leading: const KkIconBox(icon: Icons.output_rounded),
          title: Text(l10n.exportTitle),
          subtitle: KkRowSubtitle(l10n.exportHelp),
          trailing: chevron,
          onTap: () => unawaited(exportPlaintext(context, ref)),
        ),
      ],
    );
  }
}
