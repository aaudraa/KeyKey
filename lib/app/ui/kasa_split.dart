import 'package:flutter/material.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/features/vault/application/vault_entries.dart';
import 'package:keykey/features/vault/presentation/favorites_screen.dart';
import 'package:keykey/features/vault/presentation/folder_screen.dart';
import 'package:keykey/features/vault/presentation/kasa_screen.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';

/// Masaüstünde Kasa sekmesi: solda bulunulan liste (Kasa özeti, parolalar,
/// kartlar, notlar, favoriler ya da bir klasör), sağda ayrıntı. Liste
/// olmayan adreslerde (ayrıntı, çöp, rapor) son liste kalır.
class KasaSplit extends StatefulWidget {
  const new({required this.location, required this.detail, super.key});

  /// Bulunulan adres; klasör adı sorguda.
  final Uri location;
  final Widget detail;

  @override
  State<KasaSplit> createState() => _KasaSplitState();
}

/// Soldaki liste: türü ve klasörse adı.
typedef _KasaList = ({String kind, String? folder});

class _KasaSplitState extends State<KasaSplit> {
  _KasaList? _last;

  /// Adresin kendi listesi; liste değilse `null`.
  static _KasaList? _listOf(Uri uri) => switch (uri.path) {
    AppRoutes.vault => (kind: 'overview', folder: null),
    AppRoutes.logins => (kind: 'logins', folder: null),
    AppRoutes.cards => (kind: 'cards', folder: null),
    AppRoutes.notes => (kind: 'notes', folder: null),
    AppRoutes.favorites => (kind: 'favorites', folder: null),
    '${AppRoutes.vault}/klasor' => (
      kind: 'folder',
      folder: uri.queryParameters['ad'] ?? '',
    ),
    _ => null,
  };

  /// Liste olmayan adresin, önceden liste yoksa varsayılan listesi.
  static _KasaList _ownerOf(String path) {
    if (path.startsWith('${AppRoutes.cards}/')) {
      return (kind: 'cards', folder: null);
    }
    if (path.startsWith('${AppRoutes.notes}/')) {
      return (kind: 'notes', folder: null);
    }
    return (kind: 'logins', folder: null);
  }

  @override
  Widget build(BuildContext context) {
    final uri = widget.location;
    final list = _listOf(uri) ?? _last ?? _ownerOf(uri.path);
    _last = list;
    return KkSplitView(
      list: switch (list) {
        // Türler ayrı anahtarla: liste değişince arama ve seçim taşınmaz.
        (kind: 'overview', folder: _) => const KasaScreen(),
        (kind: 'cards', folder: _) => const VaultScreen(
          kind: VaultKind.card,
          key: ValueKey('cards'),
        ),
        (kind: 'notes', folder: _) => const VaultScreen(
          kind: VaultKind.note,
          key: ValueKey('notes'),
        ),
        (kind: 'favorites', folder: _) => const FavoritesScreen(),
        (kind: 'folder', :final folder?) => FolderScreen(
          name: folder,
          key: ValueKey('folder:$folder'),
        ),
        _ => const VaultScreen(key: ValueKey('logins')),
      },
      detail: widget.detail,
    );
  }
}
