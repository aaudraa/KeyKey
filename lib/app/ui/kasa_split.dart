import 'package:flutter/material.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/features/vault/application/vault_entries.dart';
import 'package:keykey/features/vault/presentation/kasa_screen.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';

/// Masaüstünde Kasa sekmesi: solda bulunulan liste (Kasa özeti, parolalar,
/// kartlar ya da notlar), sağda ayrıntı. Liste olmayan adreslerde
/// (ayrıntı, çöp, rapor) son liste kalır.
class KasaSplit extends StatefulWidget {
  const new({required this.location, required this.detail, super.key});

  /// Bulunulan adresin yolu.
  final String location;
  final Widget detail;

  @override
  State<KasaSplit> createState() => _KasaSplitState();
}

/// Soldaki listenin türü.
enum _KasaList { overview, logins, cards, notes }

class _KasaSplitState extends State<KasaSplit> {
  _KasaList? _last;

  /// Adresin kendi listesi; liste değilse `null`.
  static _KasaList? _listOf(String path) => switch (path) {
    AppRoutes.vault => _KasaList.overview,
    AppRoutes.logins => _KasaList.logins,
    AppRoutes.cards => _KasaList.cards,
    AppRoutes.notes => _KasaList.notes,
    _ => null,
  };

  /// Liste olmayan adresin, önceden liste yoksa varsayılan listesi.
  static _KasaList _ownerOf(String path) {
    if (path.startsWith('${AppRoutes.cards}/')) return _KasaList.cards;
    if (path.startsWith('${AppRoutes.notes}/')) return _KasaList.notes;
    return _KasaList.logins;
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.location;
    final list = _listOf(path) ?? _last ?? _ownerOf(path);
    _last = list;
    return KkSplitView(
      list: switch (list) {
        // Türler ayrı anahtarla: liste değişince arama ve seçim taşınmaz.
        _KasaList.overview => const KasaScreen(),
        _KasaList.logins => const VaultScreen(key: ValueKey('logins')),
        _KasaList.cards => const VaultScreen(
          kind: VaultKind.card,
          key: ValueKey('cards'),
        ),
        _KasaList.notes => const VaultScreen(
          kind: VaultKind.note,
          key: ValueKey('notes'),
        ),
      },
      detail: widget.detail,
    );
  }
}
