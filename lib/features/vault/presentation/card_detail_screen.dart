import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/app/ui/kk_menu.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_round_action.dart';
import 'package:keykey/features/vault/application/records_controller.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/card_number.dart';
import 'package:keykey/features/vault/presentation/card_face.dart';
import 'package:keykey/features/vault/presentation/detail_action_bar.dart';
import 'package:keykey/features/vault/presentation/detail_fields.dart';
import 'package:keykey/features/vault/presentation/detail_header.dart';
import 'package:keykey/features/vault/presentation/mark_used_on_open.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

enum _DetailAction { folder, trash }

/// Bir kart kaydının ayrıntısı (tasarım belgesi, "Kayıt ayrıntısı").
/// Numara, güvenlik kodu ve PIN gizli gelir.
class CardDetailScreen extends ConsumerWidget {
  const new({required this.idHex, super.key});

  final String idHex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(cardsControllerProvider);
    final item = findRecord(state, idHex);
    if (item == null) {
      return KkScaffold(
        appBar: kkAppBar(context),
        body: Center(
          child: state is RecordsLoaded<CardContent>
              ? Text(l10n.loginNotFound)
              : const CircularProgressIndicator(),
        ),
      );
    }
    final content = item.content;
    final controller = ref.read(cardsControllerProvider.notifier);

    final fields = <Widget>[
      if (content.number.isNotEmpty)
        DetailField(
          label: l10n.cardNumber,
          value: content.number,
          display: groupCardNumber(content.number),
          hidden: true,
        ),
      if (content.expiry case final expiry?)
        DetailField(label: l10n.cardExpiryShort, value: expiry.format()),
      if (content.securityCode.isNotEmpty)
        DetailField(
          label: l10n.cardSecurityCode,
          value: content.securityCode,
          hidden: true,
        ),
      if (content.pin.isNotEmpty)
        DetailField(label: l10n.cardPin, value: content.pin, hidden: true),
      if (content.cardholder.isNotEmpty)
        DetailField(label: l10n.cardholder, value: content.cardholder),
    ];

    // En sık kopyalanan alan ana düğme, sonraki ikincil.
    Future<bool> copyField(String value) =>
        copyRecordField(context, ref, item.id, value);
    final copies = [
      if (content.number.isNotEmpty)
        (l10n.detailCopyNumber, l10n.detailCopyNumber, content.number),
      if (content.expiry case final expiry?)
        (l10n.cardExpiryShort, l10n.detailCopyExpiry, expiry.format()),
    ];
    final bar = copies.isEmpty
        ? null
        : DetailActionBar(
            primaryLabel: copies.first.$1,
            primarySemantics: copies.first.$2,
            onPrimary: () => unawaited(copyField(copies.first.$3)),
            secondaryLabel: copies.length > 1 ? copies[1].$1 : null,
            secondarySemantics: copies.length > 1 ? copies[1].$2 : null,
            onSecondary: copies.length > 1
                ? () => unawaited(copyField(copies[1].$3))
                : null,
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
                    subtitle: content.cardBrand?.label,
                    face: CardFace(
                      id: item.id,
                      content: content,
                      now: DateTime.now(),
                    ),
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
                          context.push(AppRoutes.cardItemEdit(idHex)),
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
                if (fields.isNotEmpty) DetailFieldGroup(rows: fields),
                if (content.notes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  DetailFieldGroup(
                    title: l10n.loginNotes,
                    rows: [
                      DetailField(label: l10n.loginNotes, value: content.notes),
                    ],
                  ),
                ],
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
