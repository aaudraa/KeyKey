import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_group.dart';
import 'package:keykey/features/settings/application/settings_controller.dart';
import 'package:keykey/features/vault/application/login_search.dart';
import 'package:keykey/features/vault/application/vault_entries.dart';
import 'package:keykey/features/vault/presentation/vault_entry_tiles.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Kasa listesinin seçili sıralaması (ada göre ya da son değişene göre).
LoginSort watchVaultSort(WidgetRef ref) =>
    ref.watch(
      settingsControllerProvider.select((settings) => settings?.vaultSort),
    ) ??
    LoginSort.name;

/// Bir türün başlığı: Parolalar, Kartlar ya da Notlar.
String vaultKindTitle(AppLocalizations l10n, VaultKind kind) => switch (kind) {
  VaultKind.login => l10n.navPasswords,
  VaultKind.card => l10n.navCards,
  VaultKind.note => l10n.navNotes,
};

/// Bir kaydın satırı: türüne göre parola, kart ya da not satırı.
Widget vaultEntryTile(VaultEntry entry) => switch (entry) {
  LoginEntry(:final item) => LoginTile(item: item),
  CardEntry(:final item) => CardTile(item: item),
  NoteEntry(:final item) => NoteTile(item: item),
};

/// Kayıtları türlerine göre başlıklı bölümlerde gösterir: Parolalar,
/// Kartlar, Notlar; satırlar grup kutusunda. Kaydı olmayan türün bölümü
/// yoktur; hiç kayıt yoksa "Eşleşen kayıt yok." yazar. Kaydırılmaz; bir
/// kaydırma görünümünün içinde durur.
class VaultEntrySections extends StatelessWidget {
  const new({required this.entries, super.key});

  /// Sıralanmış kayıtlar; bölümler bu sırayı korur.
  final List<VaultEntry> entries;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(l10n.vaultNoResults, textAlign: TextAlign.center),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final kind in VaultKind.values)
          if (entries.where((entry) => entry.kind == kind).toList()
              case final ofKind when ofKind.isNotEmpty) ...[
            KkSectionHeader(
              title: vaultKindTitle(l10n, kind),
              count: ofKind.length,
            ),
            KkGroup(
              children: [for (final entry in ofKind) vaultEntryTile(entry)],
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

/// Kasa aramasının sonuçları: bütün türlerde, türlere göre gruplu
/// (tasarım belgesi, "Arama"). Eşleştirme listelerdeki aramayla aynıdır;
/// sır taşıyan alanlara bakılmaz, çöp kutusundakiler çıkmaz.
class VaultSearchResults extends ConsumerWidget {
  const new({required this.query, this.includeOtps = false, super.key});

  final String query;

  /// Ana sayfada 2FA hesapları da aranır (Görev 9).
  final bool includeOtps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(vaultEntriesProvider);
    if (state is! VaultEntriesLoaded) return const SizedBox.shrink();
    final matches = filterEntries(
      state.indexed,
      LoginFilter(query: query, sort: watchVaultSort(ref)),
    );
    return VaultEntrySections(entries: matches);
  }
}
