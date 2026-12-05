import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_menu.dart';
import 'package:keykey/app/ui/kk_metrics.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_round_action.dart';
import 'package:keykey/app/ui/sensitive_selectable_text.dart';
import 'package:keykey/features/vault/application/records_controller.dart';
import 'package:keykey/features/vault/data/note_content.dart';
import 'package:keykey/features/vault/presentation/detail_action_bar.dart';
import 'package:keykey/features/vault/presentation/detail_fields.dart';
import 'package:keykey/features/vault/presentation/detail_header.dart';
import 'package:keykey/features/vault/presentation/mark_used_on_open.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

enum _DetailAction { folder, trash }

/// Bir güvenli notun ayrıntısı (tasarım belgesi, "Kayıt ayrıntısı"). Metin
/// seçilebilir; kopyalama hep hassas pano kuralından geçer.
class NoteDetailScreen extends ConsumerWidget {
  const new({required this.idHex, super.key});

  final String idHex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(notesControllerProvider);
    final item = findRecord(state, idHex);
    if (item == null) {
      return KkScaffold(
        appBar: kkAppBar(context),
        body: Center(
          child: state is RecordsLoaded<NoteContent>
              ? Text(l10n.loginNotFound)
              : const CircularProgressIndicator(),
        ),
      );
    }
    final content = item.content;
    final controller = ref.read(notesControllerProvider.notifier);
    final bar = content.text.isEmpty
        ? null
        : DetailActionBar(
            primaryLabel: l10n.noteCopy,
            onPrimary: () =>
                unawaited(copyRecordField(context, ref, item.id, content.text)),
          );

    return MarkUsedOnOpen(
      id: item.id,
      child: KkScaffold(
        glow: itemToneOf(itemColorFor(item.id), theme.brightness).glow,
        appBar: kkAppBar(
          context,
          actions: [
            KkMenuButton<_DetailAction>(
              tooltip: l10n.screenMore,
              onSelected: (action) => switch (action) {
                _DetailAction.folder => unawaited(
                  moveRecordToFolderFromDetail(
                    context,
                    ref,
                    item.id,
                    (folder) => controller.moveToFolder(item, folder),
                  ),
                ),
                _DetailAction.trash => unawaited(
                  moveRecordToTrash(context, controller, item, l10n),
                ),
              },
              items: [
                KkMenuItem(
                  value: _DetailAction.folder,
                  label: l10n.moveToFolder,
                  icon: Icons.drive_file_move_outline,
                ),
                KkMenuItem(
                  value: _DetailAction.trash,
                  label: l10n.loginMoveToTrash,
                  icon: Icons.delete_outline_rounded,
                ),
              ],
            ),
          ],
        ),
        body: Stack(
          children: [
            ListView(
              padding: EdgeInsets.only(
                top: 4,
                bottom: bar == null
                    ? navClearance(context)
                    : DetailActionBar.clearance(context),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DetailHeader(
                    id: item.id,
                    name: content.name,
                    icon: Icons.sticky_note_2_rounded,
                  ),
                ),
                const SizedBox(height: 20),
                DetailRoundActions(
                  bar: bar,
                  children: [
                    KkRoundAction(
                      icon: Icons.edit_rounded,
                      label: l10n.loginEdit,
                      onPressed: () =>
                          context.push(AppRoutes.noteItemEdit(idHex)),
                    ),
                    KkRoundAction(
                      icon: content.favorite
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      label: l10n.detailFavorite,
                      selected: content.favorite,
                      onPressed: () => unawaited(
                        runRecordAction(
                          context,
                          () => controller.setFavorite(
                            item,
                            favorite: !content.favorite,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (content.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: KkGlass.of(context).fill,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(KkMetrics.cardRadius),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: SensitiveSelectableText(
                          content.text,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    ),
                  ),
                DetailFooter(folder: content.folder, updatedAt: item.updatedAt),
              ],
            ),
            if (bar != null)
              Positioned(left: 0, right: 0, bottom: 0, child: bar),
          ],
        ),
      ),
    );
  }
}
