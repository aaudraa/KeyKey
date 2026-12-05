import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/ui/kk_copy_icon.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_group.dart';
import 'package:keykey/app/ui/kk_secret_text.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/app/web_page.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';
import 'package:keykey/features/vault/application/records_controller.dart';
import 'package:keykey/features/vault/application/vault_entries.dart';
import 'package:keykey/features/vault/data/record_content.dart';
import 'package:keykey/features/vault/data/vault_record_repository.dart';
import 'package:keykey/features/vault/presentation/detail_action_bar.dart';
import 'package:keykey/features/vault/presentation/folder_picker.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Alan kutusu: grup kutusunda, aralarında ince çizgi olan satırlar;
/// [title] verilirse üstünde bölüm başlığı (özel alanlar, passkey'ler,
/// bağlı uygulamalar, parola geçmişi, not).
class DetailFieldGroup extends StatelessWidget {
  const new({required this.rows, this.title, super.key});

  final List<Widget> rows;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) KkSectionHeader(title: title),
        KkGroup(dividerIndent: 16, children: rows),
      ],
    );
  }
}

/// Ayrıntıdaki yuvarlak eylemler: yan yana, ortalanmış.
///
/// Windows görünümünde komut çubuğu: solda [bar]'ın düğmeleri (ana düğme
/// vurgu renginde), ardından aynı satırda [children]
/// (`resources/docs/windows-gorunumu.md`, "Sayfalar").
class DetailRoundActions extends StatelessWidget {
  const new({required this.children, this.bar, super.key});

  final List<Widget> children;

  /// Telefonda ayrıntının altında duran eylem çubuğu; Windows'ta komut
  /// satırına girer.
  final DetailActionBar? bar;

  @override
  Widget build(BuildContext context) {
    if (KkGlass.of(context).fluent) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [...?bar?.commands(context), ...children],
        ),
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          child,
        ],
      ],
    );
  }
}

/// Ayrıntının en altındaki soluk satır: klasör ve son değişiklik.
class DetailFooter extends StatelessWidget {
  const new({required this.folder, required this.updatedAt, super.key});

  final String? folder;
  final DateTime updatedAt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final folder = this.folder;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Text(
        [
          if (folder != null) l10n.detailInFolder(folder),
          l10n.loginLastChanged(
            MaterialLocalizations.of(context)
                .formatMediumDate(updatedAt.toLocal()),
          ),
        ].join(' · '),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Eylem çubuğundan kopyalama: hassas panoya yazar ve kayıt son
/// kullanılanlara girer.
Future<bool> copyRecordField(
  BuildContext context,
  WidgetRef ref,
  Uint8List id,
  String value,
) {
  markUsed(ref, id);
  return copySensitive(context, ref, value);
}

/// "⋮ > Klasöre taşı": klasör penceresini açar ve seçilen klasöre taşır.
/// Yeni ad öteki kayıtların klasörleriyle harf büyüklüğüne bakmadan
/// eşlenir.
Future<void> moveRecordToFolderFromDetail(
  BuildContext context,
  WidgetRef ref,
  Uint8List id,
  Future<void> Function(String? folder) move,
) async {
  final entries = switch (ref.read(vaultEntriesProvider)) {
    VaultEntriesLoaded(:final entries) =>
      entries.where((entry) => !entry.isTrashed).toList(),
    VaultEntriesLoading() || VaultEntriesFailed() => const <VaultEntry>[],
  };
  final idHex = loginIdHex(id);
  final choice = await showFolderPicker(
    context,
    folders: foldersOfEntries(entries),
    matchAgainst: foldersOfEntries(
      entries.where((entry) => loginIdHex(entry.id) != idHex),
    ),
  );
  if (choice == null || !context.mounted) return;
  await runRecordAction(context, () => move(choice.folder));
}

/// Etiketli bir değer. [hidden] ise göster düğmesine basılana kadar gizlidir.
///
/// Kilitlenince ekran kapandığı için açılan değer de yeniden gizlenir.
class DetailField extends ConsumerStatefulWidget {
  const new({
    required this.label,
    required this.value,
    super.key,
    this.hidden = false,
    this.page,
    this.display,
    this.copyText,
  });

  final String label;
  final String value;
  final bool hidden;

  /// Ekranda gösterilen biçim (ör. gruplanmış kart numarası); yoksa [value].
  final String? display;

  /// Kopyalanan metin (ör. gruplanmamış numara); yoksa [value].
  final String? copyText;

  /// Değer bir web sayfasıysa tarayıcıda açma düğmesi çıkar.
  final Uri? page;

  @override
  ConsumerState<DetailField> createState() => _DetailFieldState();
}

class _DetailFieldState extends ConsumerState<DetailField> {
  bool _revealed = false;

  @override
  void didUpdateWidget(DetailField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Kayıt düzenlenince satırlar kayabilir; açılmış değer başka bir alana
    // ya da yeni değere geçmesin.
    if (oldWidget.label != widget.label || oldWidget.value != widget.value) {
      _revealed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = KkGlass.of(context).accent;
    final concealed = widget.hidden && !_revealed;
    final theme = Theme.of(context);
    // Etiket 13 ve soluk, değer 16 (tasarım belgesi, "Kayıt ayrıntısı").
    return ListTile(
      title: Text(
        widget.label,
        style: theme.textTheme.labelMedium?.copyWith(
          fontSize: 13,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      subtitleTextStyle: theme.textTheme.bodyLarge?.copyWith(
        fontSize: 16,
        color: theme.colorScheme.onSurface,
      ),
      // Gizliyken ekran okuyucu noktaları değil "gizli" okur.
      subtitle: Semantics(
        label: concealed ? l10n.secretConcealed : null,
        excludeSemantics: concealed,
        child: widget.hidden
            ? KkSecretText(
                text: widget.display ?? widget.value,
                revealed: _revealed,
                style: const TextStyle(fontFamily: 'monospace'),
              )
            : Text(widget.display ?? widget.value),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.hidden)
            IconButton(
              tooltip: concealed ? l10n.secretShow : l10n.secretHide,
              icon: Icon(
                concealed
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: accent,
              ),
              onPressed: () => setState(() => _revealed = !_revealed),
            ),
          if (widget.page case final page?)
            IconButton(
              tooltip: l10n.loginOpenSite,
              icon: Icon(Icons.open_in_new_rounded, color: accent),
              onPressed: () => unawaited(openWebPage(context, ref, page)),
            ),
          KkCopyIcon(
            tooltip: l10n.copyField(widget.label),
            color: accent,
            onCopy: () =>
                copySensitive(context, ref, widget.copyText ?? widget.value),
          ),
        ],
      ),
    );
  }
}

/// Ayrıntı ekranındaki bir depolama işlemini (sık kullanılan, çöpe taşıma,
/// geri al) çalıştırır. Yazılamazsa kullanıcıya söyler ve `false` döner;
/// kasa kilitlendiyse bir şey söylemez, kilit ekranı geliyor.
Future<bool> runRecordAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  final rootContext = Navigator.of(context, rootNavigator: true).context;
  final message = AppLocalizations.of(context).recordActionFailed;
  try {
    await action();
    return true;
  } on VaultLockedException {
    return false;
  } on Exception {
    if (rootContext.mounted) showKkSnack(rootContext, message);
    return false;
  }
}

/// Kaydı çöp kutusuna taşır, ayrıntıyı kapatır ve geri alma bildirimi
/// gösterir. Kart ve not ayrıntısı ortak kullanır.
Future<void> moveRecordToTrash<C extends VaultItemContent<C>>(
  BuildContext context,
  RecordsController<C> controller,
  VaultRecord<C> item,
  AppLocalizations l10n,
) async {
  final rootContext = Navigator.of(context, rootNavigator: true).context;
  final moved = await runRecordAction(
    context,
    () => controller.moveToTrash(item, DateTime.now().toUtc()),
  );
  if (!moved) return;
  if (context.mounted) context.pop();
  if (!rootContext.mounted) {
    hideKkSnack();
    return;
  }
  showKkSnack(
    rootContext,
    l10n.loginMovedToTrash,
    action: KkSnackAction(
      label: l10n.loginUndo,
      onPressed: () => unawaited(
        runRecordAction(rootContext, () => controller.restoreById(item.id)),
      ),
    ),
  );
}
