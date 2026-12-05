import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:keykey/app/desktop_shortcuts.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_menu.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_round_action.dart';
import 'package:keykey/app/ui/kk_sheet.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/app/web_page.dart';
import 'package:keykey/core/platform/web_links.dart';
import 'package:keykey/features/authenticator/application/otps_controller.dart';
import 'package:keykey/features/authenticator/presentation/linked_otp_tile.dart';
import 'package:keykey/features/authenticator/presentation/otp_display.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/data/login_passkey.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:keykey/features/vault/presentation/detail_action_bar.dart';
import 'package:keykey/features/vault/presentation/detail_fields.dart';
import 'package:keykey/features/vault/presentation/detail_header.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/features/vault/presentation/mark_used_on_open.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

enum _DetailAction { folder, trash }

/// Bir parola kaydının ayrıntısı (tasarım belgesi, "Kayıt ayrıntısı").
/// Parolalar varsayılan olarak gizlidir.
class LoginDetailScreen extends ConsumerWidget {
  const new({required this.idHex, super.key});

  final String idHex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = findLogin(
      ref.watch(loginsControllerProvider),
      idHex,
    )?.content;
    VoidCallback? copy(String? value) => value == null || value.isEmpty
        ? null
        : () => unawaited(copySensitive(context, ref, value));
    return DesktopCommandScope(
      commands: DesktopCommands(
        copyPassword: copy(content?.password),
        copyUsername: copy(content?.username),
      ),
      child: _buildScreen(context, ref),
    );
  }

  Widget _buildScreen(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(loginsControllerProvider);
    final item = findLogin(state, idHex);
    if (item == null) {
      return KkScaffold(
        appBar: kkAppBar(context),
        body: Center(
          child: state is LoginsLoaded
              ? Text(l10n.loginNotFound)
              : const CircularProgressIndicator(),
        ),
      );
    }
    final content = item.content;
    final controller = ref.read(loginsControllerProvider.notifier);
    final linkedOtps = otpsLinkedTo(ref.watch(otpsControllerProvider), item.id);
    final site = content.urls.isEmpty ? null : webPageUri(content.urls.first);

    // Giriş bilgileri başlıksız alan kutusunda; öteki bölümler başlıklı
    // grup kutularında.
    final access = <Widget>[
      if (content.username.isNotEmpty)
        DetailField(label: l10n.loginUsername, value: content.username),
      if (content.password.isNotEmpty)
        DetailField(
          label: l10n.loginPassword,
          value: content.password,
          hidden: true,
        ),
      for (final otp in linkedOtps)
        LinkedOtpTile(key: ValueKey(otpIdHex(otp)), item: otp),
      for (final url in content.urls)
        DetailField(label: l10n.loginUrl, value: url, page: webPageUri(url)),
    ];
    final sections = <(String, List<Widget>)>[
      (
        l10n.detailCustomFields,
        [
          for (final field in content.customFields)
            DetailField(
              label: field.name,
              value: field.value,
              hidden: field.hidden,
            ),
        ],
      ),
      (
        l10n.detailPasskeys,
        [
          for (final passkey in content.passkeys)
            _PasskeyTile(
              key: ValueKey(passkey.credentialIdB64),
              passkey: passkey,
              onDelete: () =>
                  unawaited(_deletePasskey(context, controller, item, passkey)),
            ),
        ],
      ),
      (
        l10n.detailApps,
        [
          for (final app in content.apps)
            ListTile(
              leading: Icon(
                Icons.android_rounded,
                color: KkGlass.of(context).accent,
              ),
              title: Text(l10n.loginApp, style: theme.textTheme.labelMedium),
              subtitle: Text(app.packageName),
            ),
        ],
      ),
      (
        l10n.loginHistory(content.passwordHistory.length),
        [
          for (final entry in content.passwordHistory)
            DetailField(
              label: MaterialLocalizations.of(context)
                  .formatMediumDate(entry.changedAt.toLocal()),
              value: entry.password,
              hidden: true,
            ),
        ],
      ),
      (
        l10n.loginNotes,
        [
          if (content.notes.isNotEmpty)
            DetailField(label: l10n.loginNotes, value: content.notes),
        ],
      ),
    ];

    final hasPassword = content.password.isNotEmpty;
    final hasUsername = content.username.isNotEmpty;
    Future<bool> copyField(String value) =>
        copyRecordField(context, ref, item.id, value);
    final bar = !hasPassword && !hasUsername
        ? null
        : DetailActionBar(
            primaryLabel: hasPassword
                ? l10n.vaultCopyPassword
                : l10n.detailCopyUsername,
            onPrimary: () => unawaited(
              copyField(hasPassword ? content.password : content.username),
            ),
            secondaryLabel: hasPassword && hasUsername
                ? l10n.loginUsername
                : null,
            secondarySemantics: l10n.detailCopyUsername,
            onSecondary: () => unawaited(copyField(content.username)),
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
                  _moveToTrash(context, controller, item, l10n),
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
                    subtitle: content.urls.isEmpty
                        ? null
                        : siteLabel(content.urls.first),
                    login: content,
                    heroTag: loginAvatarHeroTag(idHex),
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
                          context.push(AppRoutes.vaultItemEdit(idHex)),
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
                    if (site != null)
                      KkRoundAction(
                        icon: Icons.open_in_new_rounded,
                        label: l10n.loginOpenSite,
                        onPressed: () =>
                            unawaited(openWebPage(context, ref, site)),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (access.isNotEmpty) DetailFieldGroup(rows: access),
                for (final (title, rows) in sections)
                  if (rows.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    DetailFieldGroup(title: title, rows: rows),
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

  Future<void> _deletePasskey(
    BuildContext context,
    LoginsController controller,
    LoginItem item,
    LoginPasskey passkey,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showKkConfirm(
      context,
      title: l10n.loginPasskeyDeleteTitle,
      message: l10n.loginPasskeyDeleteMessage(passkey.rpId),
      confirmLabel: l10n.loginPasskeyDeleteConfirm,
      cancelLabel: l10n.loginPasskeyDeleteCancel,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final id = passkey.credentialIdB64;
    // Ekranın elindeki kopya eskimiş olabilir; değişiklik kaydın en son
    // haline uygulanır ve yalnızca bu passkey çıkar.
    final deleted = await runRecordAction(
      context,
      () => controller.changePasskeys(
        item,
        (content) => content.copyWith(
          passkeys: [
            for (final p in content.passkeys)
              if (p.credentialIdB64 != id) p,
          ],
        ),
      ),
    );
    if (deleted && context.mounted) {
      showKkSnack(context, l10n.loginPasskeyDeleted);
    }
  }

  Future<void> _moveToTrash(
    BuildContext context,
    LoginsController controller,
    LoginItem item,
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
}

/// Kayıttaki bir passkey: site, hesap, oluşturulma tarihi ve silme düğmesi.
/// Passkey düzenlenmez; yalnızca görülür ve silinir.
class _PasskeyTile extends StatelessWidget {
  const new({required this.passkey, required this.onDelete, super.key});

  final LoginPasskey passkey;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Orta tarih biçimi Türkçede yılı göstermiyor; passkey yıllarca kalır.
    final created = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(passkey.createdAt.toLocal());
    final user = passkey.userName.isNotEmpty
        ? passkey.userName
        : passkey.userDisplayName;
    return ListTile(
      leading: Icon(Icons.key_rounded, color: KkGlass.of(context).accent),
      title: Text(l10n.loginPasskey, style: theme.textTheme.labelMedium),
      subtitle: Text(
        [
          if (user.isEmpty)
            passkey.rpId
          else
            l10n.loginPasskeySummary(passkey.rpId, user),
          l10n.loginPasskeyCreated(created),
        ].join('\n'),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline_rounded),
        tooltip: l10n.loginPasskeyDelete,
        onPressed: onDelete,
      ),
    );
  }
}
