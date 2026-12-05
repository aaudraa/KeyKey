import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:keykey/features/vault/presentation/detail_fields.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

enum _LoginCommand { copyUsername, copyPassword, edit, favorite, trash }

/// Windows'ta parola satırına sağ tıklayınca açılan menü: kullanıcı adını
/// ya da parolayı kopyala, düzenle, favori, çöp kutusuna taşı. Tasarım:
/// `resources/docs/windows-gorunumu.md`, "Sayfalar".
Future<void> showLoginContextMenu(
  BuildContext context,
  WidgetRef ref,
  LoginItem item,
  Offset position,
) async {
  final l10n = AppLocalizations.of(context);
  final content = item.content;
  final overlay =
      Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
  final rootContext = Navigator.of(context, rootNavigator: true).context;
  PopupMenuItem<_LoginCommand> entry(
    _LoginCommand value,
    IconData icon,
    String label,
  ) => PopupMenuItem(
    value: value,
    height: 36,
    child: Row(
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 12),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    ),
  );
  final command = await showMenu<_LoginCommand>(
    context: context,
    constraints: const BoxConstraints(minWidth: 200, maxWidth: 360),
    position: RelativeRect.fromRect(
      position & const Size(1, 1),
      Offset.zero & overlay.size,
    ),
    items: [
      if (content.username.isNotEmpty)
        entry(
          _LoginCommand.copyUsername,
          Icons.person_outline_rounded,
          l10n.detailCopyUsername,
        ),
      if (content.password.isNotEmpty)
        entry(
          _LoginCommand.copyPassword,
          Icons.content_copy_rounded,
          l10n.vaultCopyPassword,
        ),
      const PopupMenuDivider(height: 9),
      entry(_LoginCommand.edit, Icons.edit_outlined, l10n.loginEdit),
      entry(
        _LoginCommand.favorite,
        content.favorite ? Icons.star_rounded : Icons.star_outline_rounded,
        content.favorite ? l10n.loginUnfavorite : l10n.loginFavorite,
      ),
      const PopupMenuDivider(height: 9),
      entry(
        _LoginCommand.trash,
        Icons.delete_outline_rounded,
        l10n.loginMoveToTrash,
      ),
    ],
  );
  if (command == null || !context.mounted) return;
  final controller = ref.read(loginsControllerProvider.notifier);
  switch (command) {
    case _LoginCommand.copyUsername:
      await copyRecordField(context, ref, item.id, content.username);
    case _LoginCommand.copyPassword:
      await copyRecordField(context, ref, item.id, content.password);
    case _LoginCommand.edit:
      unawaited(context.push(AppRoutes.vaultItemEdit(loginIdHex(item.id))));
    case _LoginCommand.favorite:
      await runRecordAction(
        context,
        () => controller.setFavorite(item, favorite: !content.favorite),
      );
    case _LoginCommand.trash:
      final moved = await runRecordAction(
        context,
        () => controller.moveToTrash(item, DateTime.now().toUtc()),
      );
      if (!moved || !rootContext.mounted) return;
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
}
