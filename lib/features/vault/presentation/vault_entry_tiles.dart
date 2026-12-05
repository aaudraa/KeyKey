import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/last_saved.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_card.dart';
import 'package:keykey/app/ui/kk_copy_icon.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/app/ui/record_avatar.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/card_number.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:keykey/features/vault/data/vault_record_repository.dart';
import 'package:keykey/features/vault/presentation/login_context_menu.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/features/vault/presentation/vault_screen.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Toplu seçimde bir satırın durumu ve seçimi değiştiren dokunuş.
final class TileSelection {
  const new({required this.selected, required this.onToggle});

  final bool selected;
  final VoidCallback onToggle;
}

/// Seçim modunda kayıt simgesinin yerine geçen daire.
class _SelectMark extends StatelessWidget {
  const new({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox.square(
      dimension: 40,
      child: Icon(
        selected
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        size: 28,
        color: selected
            ? KkGlass.of(context).accent
            : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Kasa listesinde parola satırı.
class LoginTile extends ConsumerWidget {
  const new({required this.item, this.selection, this.onLongPress, super.key});

  final LoginItem item;

  /// Toplu seçim açıkken dolu: dokunma seçer, kopyalama düğmesi yok.
  final TileSelection? selection;

  /// Seçimi başlatır.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final glass = KkGlass.of(context);
    final content = item.content;
    final name = content.name.trim();
    final idHex = loginIdHex(item.id);
    final title = Text(name.isEmpty ? '—' : name);
    final selection = this.selection;
    return KkCard(
      flash: watchLastSaved(ref, savedLoginKey(idHex)),
      selected: selection?.selected,
      onLongPress: onLongPress,
      longPressHint: onLongPress == null ? null : l10n.selectHint,
      title: content.favorite || content.passkeys.isNotEmpty
          ? Row(
              children: [
                Flexible(child: title),
                if (content.favorite) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.star_rounded,
                    size: 14,
                    color: glass.accent,
                    semanticLabel: l10n.favoriteMark,
                  ),
                ],
                if (content.passkeys.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.key_rounded,
                    size: 14,
                    color: glass.accent,
                    semanticLabel: l10n.passkeyMark,
                  ),
                ],
              ],
            )
          : title,
      subtitle: content.username.isEmpty ? null : Text(content.username),
      leading: selection != null
          ? _SelectMark(selected: selection.selected)
          : Hero(
              tag: loginAvatarHeroTag(idHex),
              child: RecordAvatar(
                id: item.id,
                login: content,
                name: content.name,
              ),
            ),
      trailing: content.password.isEmpty || selection != null
          ? null
          : KkCopyIcon(
              tooltip: l10n.vaultCopyPassword,
              color: glass.accent,
              onCopy: () {
                markUsed(ref, item.id);
                return copySensitive(context, ref, content.password);
              },
            ),
      onTap: selection != null
          ? selection.onToggle
          : () => kkOpenItem(context, AppRoutes.vaultItem(idHex)),
      // Windows: sağ tık menüsü (toplu seçimde yok).
      onSecondaryTapUp: glass.fluent && selection == null
          ? (details) => unawaited(
              showLoginContextMenu(context, ref, item, details.globalPosition),
            )
          : null,
    );
  }
}

/// Favori kayıtta adın yanında küçük yıldız.
Widget _titleWithStar(
  BuildContext context,
  String name, {
  required bool favorite,
}) {
  final title = Text(name);
  if (!favorite) return title;
  return Row(
    children: [
      Flexible(child: title),
      const SizedBox(width: 4),
      Icon(
        Icons.star_rounded,
        size: 14,
        color: KkGlass.of(context).accent,
        semanticLabel: AppLocalizations.of(context).favoriteMark,
      ),
    ],
  );
}

/// Kartın liste ve çöp satırındaki özeti: "Visa •••• 4242 · 12/28".
String cardSummary(AppLocalizations l10n, CardContent content, DateTime now) {
  final number = content.number;
  final expiry = content.expiry;
  return [
    if (number.isNotEmpty)
      [?content.cardBrand?.label, '•••• ${lastFour(number)}'].join(' '),
    if (expiry != null && expiry.isExpiredAt(now))
      l10n.cardExpired
    else if (expiry != null)
      expiry.format(),
  ].join(' · ');
}

/// Kartın listede görünen adı; ad boşsa marka ve son dört hane.
String cardTitle(CardContent content) {
  final name = content.displayName;
  return name.isEmpty ? '—' : name;
}

/// Kasa listesinde kart satırı. Tam numara görünmez, düğme kopyalar.
class CardTile extends ConsumerWidget {
  const new({required this.item, this.selection, this.onLongPress, super.key});

  final CardItem item;
  final TileSelection? selection;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final glass = KkGlass.of(context);
    final content = item.content;
    final idHex = loginIdHex(item.id);
    final summary = cardSummary(l10n, content, DateTime.now());
    final selection = this.selection;
    return KkCard(
      flash: watchLastSaved(ref, savedCardKey(idHex)),
      selected: selection?.selected,
      onLongPress: onLongPress,
      longPressHint: onLongPress == null ? null : l10n.selectHint,
      title: _titleWithStar(
        context,
        cardTitle(content),
        favorite: content.favorite,
      ),
      subtitle: summary.isEmpty ? null : Text(summary),
      leading: selection != null
          ? _SelectMark(selected: selection.selected)
          : RecordAvatar(
              id: item.id,
              login: null,
              name: content.name,
              icon: Icons.credit_card_rounded,
            ),
      trailing: content.number.isEmpty || selection != null
          ? null
          : KkCopyIcon(
              tooltip: l10n.cardCopyNumber,
              color: glass.accent,
              onCopy: () {
                markUsed(ref, item.id);
                return copySensitive(context, ref, content.number);
              },
            ),
      onTap: selection != null
          ? selection.onToggle
          : () => kkOpenItem(context, AppRoutes.cardItem(idHex)),
    );
  }
}

/// Kasa listesinde not satırı. Metin listede gösterilmez: not çoğu zaman
/// sırrın kendisidir.
class NoteTile extends ConsumerWidget {
  const new({required this.item, this.selection, this.onLongPress, super.key});

  final NoteItem item;
  final TileSelection? selection;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = item.content;
    final idHex = loginIdHex(item.id);
    final name = content.name.trim();
    final selection = this.selection;
    return KkCard(
      flash: watchLastSaved(ref, savedNoteKey(idHex)),
      selected: selection?.selected,
      onLongPress: onLongPress,
      longPressHint: onLongPress == null
          ? null
          : AppLocalizations.of(context).selectHint,
      title: _titleWithStar(
        context,
        name.isEmpty ? '—' : name,
        favorite: content.favorite,
      ),
      leading: selection != null
          ? _SelectMark(selected: selection.selected)
          : RecordAvatar(
              id: item.id,
              login: null,
              name: content.name,
              icon: Icons.sticky_note_2_outlined,
            ),
      onTap: selection != null
          ? selection.onToggle
          : () => kkOpenItem(context, AppRoutes.noteItem(idHex)),
    );
  }
}
