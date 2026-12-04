import 'package:flutter/material.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_group.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Kasa sekmesinin özeti: parolalar, kartlar ve notlar (tasarım belgesi,
/// "Kasa"). Bu sürümde yalnızca üç listenin satırları; özetin tamamı
/// Görev 8'de kurulur.
class KasaScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return KkScaffold(
      glow: KkGlass.of(context).glow,
      appBar: kkRootAppBar(context, title: l10n.navVault),
      body: ListView(
        padding: const EdgeInsets.only(top: 8),
        children: [
          KkGroup(
            children: [
              for (final (icon, label, location) in [
                (Icons.key_rounded, l10n.navPasswords, AppRoutes.logins),
                (Icons.credit_card_rounded, l10n.navCards, AppRoutes.cards),
                (Icons.sticky_note_2_rounded, l10n.navNotes, AppRoutes.notes),
              ])
                ListTile(
                  minTileHeight: KkSection.rowHeight,
                  leading: KkIconBox(icon: icon),
                  title: Text(label),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => kkOpenItem(context, location),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
