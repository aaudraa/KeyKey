import 'package:flutter/material.dart';
import 'package:keykey/app/secret_field.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_sheet.dart';
import 'package:keykey/features/vault/presentation/folder_suggestions.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Klasör penceresini açar: var olan klasörler, yeni klasör ve klasörden
/// çıkarma. Vazgeçilirse `null`. Yeni ad [matchAgainst]'teki klasörlerle
/// harf büyüklüğüne bakmadan eşlenir. Listede seçim ve kayıt ayrıntısı
/// ortak kullanır.
Future<FolderChoice?> showFolderPicker(
  BuildContext context, {
  required List<String> folders,
  required List<String> matchAgainst,
}) => showKkSheet<FolderChoice>(
  context,
  builder: (context) =>
      _FolderSheet(folders: folders, matchAgainst: matchAgainst),
);

/// Klasör penceresinin sonucu: `null` klasörden çıkarır.
final class FolderChoice {
  const new(this.folder);

  final String? folder;
}

/// Kayıtları taşımak için klasör penceresi: var olan klasörler, yeni
/// klasör ve klasörden çıkarma.
class _FolderSheet extends StatefulWidget {
  const new({required this.folders, required this.matchAgainst});

  final List<String> folders;

  /// Yeni yazılan adın harf büyüklüğüyle eşleneceği klasörler.
  final List<String> matchAgainst;

  @override
  State<_FolderSheet> createState() => _FolderSheetState();
}

class _FolderSheetState extends State<_FolderSheet> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submitNew() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(
      context,
      FolderChoice(matchExistingFolder(name, widget.matchAgainst)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = KkGlass.of(context).accent;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.moveToFolder,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              for (final folder in widget.folders)
                ListTile(
                  leading: Icon(Icons.folder_outlined, color: accent),
                  title: Text(folder),
                  onTap: () => Navigator.pop(context, FolderChoice(folder)),
                ),
              ListTile(
                leading: Icon(Icons.folder_off_outlined, color: accent),
                title: Text(l10n.folderRemove),
                onTap: () => Navigator.pop(context, const FolderChoice(null)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: SecretField(
                        controller: _name,
                        label: l10n.folderNew,
                        obscure: false,
                        plain: PlainKeyboard.text,
                        onSubmitted: (_) => _submitNew(),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _name.text.trim().isEmpty ? null : _submitNew,
                      child: Text(l10n.folderMove),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
