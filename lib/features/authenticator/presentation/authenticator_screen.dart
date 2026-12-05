import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:keykey/app/desktop_shortcuts.dart';
import 'package:keykey/app/last_saved.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/secret_field.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_animated_items.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_load_failed.dart';
import 'package:keykey/app/ui/kk_menu.dart';
import 'package:keykey/app/ui/kk_sheet.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/authenticator/application/otp_clock.dart';
import 'package:keykey/features/authenticator/application/otp_search.dart';
import 'package:keykey/features/authenticator/application/otp_visibility.dart';
import 'package:keykey/features/authenticator/application/otps_controller.dart';
import 'package:keykey/features/authenticator/data/otp_parameters.dart';
import 'package:keykey/features/authenticator/data/otp_repository.dart';
import 'package:keykey/features/authenticator/presentation/otp_clock_builder.dart';
import 'package:keykey/features/authenticator/presentation/otp_code_tile.dart';
import 'package:keykey/features/authenticator/presentation/otp_display.dart';
import 'package:keykey/features/authenticator/presentation/otp_gate.dart';
import 'package:keykey/features/authenticator/presentation/scanned_code_handler.dart';
import 'package:keykey/features/lock/presentation/lock_button.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// 2FA kodlarının listesi.
///
/// TOTP hesabı varken liste [OtpClockBuilder] ile saniyede birkaç kez
/// yenilenir. Sekme arka plandayken `go_router` `TickerMode`'u kapatır,
/// geri sayım da durur.
enum _ScreenAction { clockHelp, trash }

class AuthenticatorScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AuthenticatorScreen> createState() =>
      _AuthenticatorScreenState();
}

class _AuthenticatorScreenState extends ConsumerState<AuthenticatorScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();

  /// Windows: ekran odaktayken Ctrl+V panodaki QR görselini okur.
  final _pasteFocus = FocusNode(debugLabel: 'otp-paste');

  /// Bu ekranda üretilmiş HOTP kodları, hesap kimliğine göre, üretildikten
  /// sonraki parametrelerle. Hesap düzenlenirse (anahtar, sayaç) kod artık
  /// geçersizdir ve gösterilmez. Kasa kilitlenince ekran kapanır ve bunlar da
  /// gider.
  final Map<String, (String, OtpParameters?)> _hotpCodes = {};

  String? _hotpCodeOf(OtpItem item) => switch (_hotpCodes[otpIdHex(item)]) {
    (final code, final shownFor) when shownFor == item.content.parameters =>
      code,
    _ => null,
  };

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    _pasteFocus.dispose();
    super.dispose();
  }

  DateTime _now() => ref.read(otpClockProvider)();

  Future<void> _copy(String code) => copySensitive(context, ref, code);

  Future<void> _generate(OtpItem item) async {
    // Sayaç en büyük değerde; artırılırsa eksiye taşardı.
    if (item.content.parameters.counterExhausted) {
      kkSnackFor(context)(AppLocalizations.of(context).otpCounterExhausted);
      return;
    }
    final controller = ref.read(otpsControllerProvider.notifier);
    try {
      final code = await controller.nextHotpCode(item);
      if (!mounted) return;
      final shownFor = switch (ref.read(otpsControllerProvider)) {
        OtpsLoaded(:final byId) => byId(item.id)?.content.parameters,
        OtpsLoading() || OtpsFailed() => null,
      };
      setState(() => _hotpCodes[otpIdHex(item)] = (code, shownFor));
    } on VaultLockedException {
      // Kasa kilitlendi, yönlendirme kilit ekranına gidiyor.
    } on OtpNotFoundException {
      // Hesap bu sırada silindi, liste zaten güncellendi.
    }
  }

  Future<void> _onAction(OtpItem item, OtpTileAction action) async {
    final controller = ref.read(otpsControllerProvider.notifier);
    try {
      switch (action) {
        case OtpTileAction.edit:
          await context.push(AppRoutes.authenticatorItemEdit(otpIdHex(item)));
        case OtpTileAction.favorite:
          await controller.setFavorite(item, favorite: !item.content.favorite);
        case OtpTileAction.trash:
          final l10n = AppLocalizations.of(context);
          await controller.moveToTrash(item, DateTime.now().toUtc());
          if (!mounted) return;
          showKkSnack(
            context,
            l10n.loginMovedToTrash,
            action: KkSnackAction(
              label: l10n.loginUndo,
              onPressed: () => unawaited(controller.restoreById(item.id)),
            ),
          );
      }
    } on VaultLockedException {
      // Kasa kilitlendi, yönlendirme kilit ekranına gidiyor.
    } on OtpNotFoundException {
      // Hesap bu sırada silindi, liste zaten güncellendi.
    }
  }

  /// Ctrl+F: liste başa döner, arama kutusu odaklanır.
  void _focusSearch() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _searchFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => DesktopCommandScope(
    commands: DesktopCommands(search: _focusSearch),
    child: _buildScreen(context),
  );

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(otpsControllerProvider);
    if (state is! OtpsLoaded) _hotpCodes.clear();

    final screen = KkScaffold(
      glow: KkGlass.of(context).glow,
      appBar: kkRootAppBar(
        context,
        title: l10n.navAuthenticator,
        actions: [
          if (state is OtpsLoaded &&
              state.active.isNotEmpty &&
              ref.watch(otpCodesVisibleProvider) == true)
            KkBarSearchButton(
              tooltip: l10n.vaultSearch,
              scrollController: _scroll,
              focusNode: _searchFocus,
            ),
          KkMenuButton<_ScreenAction>(
            tooltip: l10n.screenMore,
            onSelected: (action) => switch (action) {
              _ScreenAction.clockHelp => unawaited(
                showClockHelp(context, _now()),
              ),
              _ScreenAction.trash => unawaited(
                context.push(AppRoutes.authenticatorTrash),
              ),
            },
            items: [
              KkMenuItem(
                value: _ScreenAction.clockHelp,
                label: l10n.otpClockHelp,
                icon: Icons.schedule_rounded,
              ),
              KkMenuItem(
                value: _ScreenAction.trash,
                label: l10n.trashTitle,
                icon: Icons.delete_outline_rounded,
              ),
            ],
          ),
          const KkLockButton(),
        ],
      ),
      body: switch (state) {
        OtpsLoading() => const Center(child: CircularProgressIndicator()),
        OtpsFailed() => KkLoadFailed(
          onRetry: () =>
              unawaited(ref.read(otpsControllerProvider.notifier).retry()),
        ),
        OtpsLoaded() => switch (ref.watch(otpCodesVisibleProvider)) {
          null => const Center(child: CircularProgressIndicator()),
          false => const OtpGate(),
          true => _loaded(context, l10n, state),
        },
      },
    );
    if (!ref.watch(platformCapabilitiesProvider).clipboardImage) return screen;
    return Focus(
      focusNode: _pasteFocus,
      autofocus: true,
      onKeyEvent: _onPasteKey,
      child: screen,
    );
  }

  /// Ctrl+V yalnızca odak başka bir alanda değilken: arama kutusunda normal
  /// yapıştırma sürer.
  KeyEventResult _onPasteKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.keyV ||
        !HardwareKeyboard.instance.isControlPressed ||
        FocusManager.instance.primaryFocus != _pasteFocus) {
      return KeyEventResult.ignored;
    }
    unawaited(readQrFromClipboard(context, ref));
    return KeyEventResult.handled;
  }

  Widget _loaded(
    BuildContext context,
    AppLocalizations l10n,
    OtpsLoaded state,
  ) {
    final visible = visibleOtps(state.items, _search.text);
    final hasAccounts = state.active.isNotEmpty;

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasAccounts)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SecretField(
              controller: _search,
              plain: PlainKeyboard.text,
              focusNode: _searchFocus,
              label: l10n.vaultSearch,
              obscure: false,
              search: true,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
            ),
          ),
        if (state.unreadableCount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: KkStatusCard(
              tone: KkTone.bad,
              icon: Icons.warning_amber_rounded,
              title: l10n.vaultUnreadable(state.unreadableCount),
            ),
          ),
        if (visible.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              l10n.otpTapHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );

    return OtpClockBuilder(
      // TOTP yoksa saati izlemeye gerek yok, pil harcanmaz.
      active: visible.any((item) => item.content.parameters.isTimeBased),
      builder: (context, now) => KkItemsView<OtpItem>(
        header: header,
        controller: _scroll,
        grouped: true,
        items: visible,
        keyOf: otpIdHex,
        // Altta yüzen menü için boşluk.
        padding: EdgeInsets.fromLTRB(16, 4, 16, navClearance(context)),
        empty: hasAccounts
            ? Text(l10n.otpNoResults, textAlign: TextAlign.center)
            : const _EmptyAccounts(),
        // Kart kendi Consumer'ında izler: öğeler saatle her saniye
        // yeniden kurulur ve ekranın ref'iyle yapılan seçici
        // izlemeler her seferinde yeni dinleyici bırakırdı.
        itemBuilder: (context, item, index) => Consumer(
          builder: (context, ref, _) {
            final loginId = item.content.loginId;
            return OtpCodeTile(
              key: ValueKey(otpIdHex(item)),
              item: item,
              now: now,
              flash: watchLastSaved(ref, savedOtpKey(otpIdHex(item))),
              linkedLogin: loginId == null
                  ? null
                  : findLogin(
                      ref.watch(loginsControllerProvider),
                      loginIdHex(loginId),
                    )?.content,
              hotpCode: _hotpCodeOf(item),
              onCopy: (code) {
                markUsed(ref, item.id, otp: true);
                unawaited(_copy(code));
              },
              onGenerate: () => unawaited(_generate(item)),
              onAction: (action) => unawaited(_onAction(item, action)),
            );
          },
        ),
      ),
    );
  }
}

/// Kodlar tutmadığında saatin neden önemli olduğunu anlatır.
Future<void> showClockHelp(BuildContext context, DateTime now) {
  final l10n = AppLocalizations.of(context);
  final locale = Localizations.localeOf(context).toLanguageTag();
  final local = now.toLocal();
  final offset = local.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final hours = offset.inHours.abs().toString().padLeft(2, '0');
  final minutes = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
  final time =
      '${DateFormat.yMMMd(locale).add_Hms().format(local)} '
      '(UTC$sign$hours:$minutes)';
  return showKkSheet<void>(
    context,
    builder: (context) => KkSheetContent(
      title: l10n.otpClockHelpTitle,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.otpClose),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.otpClockHelpBody),
          const SizedBox(height: 16),
          Text(
            l10n.otpClockNow(time),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

/// Hesap yok: "+" ipucu ve başka doğrulama uygulamasından gelen kullanıcı
/// için aktarma kısayolu.
class _EmptyAccounts extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.otpEmpty, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        TextButton.icon(
          icon: const Icon(Icons.download_rounded),
          label: Text(l10n.otpAddImport),
          onPressed: () => unawaited(importFromFile(context, ref)),
        ),
      ],
    );
  }
}
