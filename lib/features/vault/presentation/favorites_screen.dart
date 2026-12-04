import 'package:flutter/material.dart';
import 'package:keykey/features/vault/application/login_search.dart';
import 'package:keykey/features/vault/presentation/folder_screen.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Bütün favoriler, türlerine göre bölümler hâlinde; Kasa'daki favori
/// karolarının "›" düğmesi açar.
class FavoritesScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => VaultSectionsScreen(
    title: AppLocalizations.of(context).vaultFavorites,
    filter: const LoginFilter(favoritesOnly: true),
  );
}
