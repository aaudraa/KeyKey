import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/app/ui/kk_sheet.dart';
import 'package:keykey/app/ui/record_avatar.dart';
import 'package:keykey/core/platform/desktop_settings.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/authenticator/application/otp_clock.dart';
import 'package:keykey/features/authenticator/application/otp_generator.dart';
import 'package:keykey/features/authenticator/application/otp_visibility.dart';
import 'package:keykey/features/authenticator/application/otps_controller.dart';
import 'package:keykey/features/authenticator/data/otp_repository.dart';
import 'package:keykey/features/authenticator/presentation/otp_gate.dart';
import 'package:keykey/features/autofill/application/autofill_matches.dart';
import 'package:keykey/features/autofill/application/autofill_otp.dart';
import 'package:keykey/features/autofill/application/browser_bridge.dart';
import 'package:keykey/features/autofill/application/quick_fill_controller.dart';
import 'package:keykey/features/autofill/domain/login_matcher.dart';
import 'package:keykey/features/autofill/domain/quick_fill_ranking.dart';
import 'package:keykey/features/autofill/domain/quick_fill_target.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/vault/application/login_search.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Kısayolla doldurmanın seçim ekranı: kip açıkken ve kasa açıkken
/// uygulamanın üstünde. Kasa kilitliyse çizilmez, alttaki kilit ekranı
/// görünür; kilit açılınca gelir. Tasarım: `resources/docs/
/// masaustu-doldurma.md`, "Kullanıcının gördüğü".
/// Testler seçim ekranını bununla bulur.
const ValueKey<String> quickFillPanelKey = ValueKey('quick-fill-panel');

class QuickFillOverlay extends ConsumerWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Zen eklentisinin köprüsü uygulama açık kaldıkça dinlesin.
    ref.listen(browserBridgeProvider, (_, _) {});
    final state = ref.watch(quickFillControllerProvider);
    final open = ref.watch(vaultControllerProvider) is VaultOpen;
    if (state is QuickFillIdle || !open) return child;
    return Stack(
      children: [
        child,
        // Yönlendiricinin üstünde Navigator yok; metin kutusu, ipuçları ve
        // kimlik onayı penceresi (Alt+K) için kendi Navigator'ı. Sayfa bir
        // kez kurulur, bu yüzden panel durumu kendisi izler.
        Positioned.fill(
          child: Navigator(
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => const FocusScope(
                key: quickFillPanelKey,
                autofocus: true,
                child: Material(child: SafeArea(child: _Panel())),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Panel extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(quickFillControllerProvider)) {
        QuickFillIdle() => const SizedBox.shrink(),
        QuickFillActive(:final target) => _Picker(target: target),
        QuickFillFailed(:final reason) => _Failure(reason: reason),
        QuickFillArmed() => const _Armed(),
      };
}

String _displayName(QuickFillTarget target) {
  final title = target.siteTitle;
  if (title.isNotEmpty) return title;
  final exe = target.exeName;
  return exe.endsWith('.exe') ? exe.substring(0, exe.length - 4) : exe;
}

class _Picker extends ConsumerStatefulWidget {
  const new({required this.target});

  final QuickFillTarget target;

  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  int _selected = 0;
  Future<Uint8List?>? _lastChoice;

  @override
  void initState() {
    super.initState();
    // Alttaki uygulamanın odaklı kutusu odağı tutmasın.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  QuickFillController get _controller =>
      ref.read(quickFillControllerProvider.notifier);

  /// Eklentiyle doldururken kayıt bu sitenin değilse ya da sayfa şifresizse
  /// önce onay (güvenlik tasarımı, "Şüpheli durumlar"; tarayıcı eklentisi).
  Future<void> _fill(
    LoginItem item,
    QuickFillAction action, {
    String otpCode = '',
  }) async {
    final frame = widget.target.frame;
    if (frame != null) {
      final suffixes = ref.read(publicSuffixListProvider).value;
      final foreign =
          suffixes == null ||
          webMatchKind(item, frame.origin.host, suffixes) == null;
      if (foreign || !frame.origin.isSecure) {
        final l10n = AppLocalizations.of(context);
        final confirmed = await showKkConfirm(
          context,
          title: foreign
              ? l10n.quickFillForeignTitle
              : l10n.quickFillInsecureTitle,
          message: [
            if (foreign)
              l10n.quickFillForeignBody(item.content.name, frame.origin.host),
            if (!frame.origin.isSecure)
              l10n.quickFillInsecureBody(frame.origin.host),
          ].join('\n\n'),
          confirmLabel: l10n.quickFillFillAnyway,
          cancelLabel: l10n.quickFillCancel,
          destructive: true,
        );
        if (!confirmed || !mounted) return;
      }
    }
    await _controller.fill(item, action, otpCode: otpCode);
  }

  /// Alt+K: ek onay açıksa ve bu oturumda verilmediyse önce kimlik onayı.
  Future<void> _fillOtp(LoginItem item, OtpItem otp) async {
    if (ref.read(otpCodesVisibleProvider) != true) {
      await revealOtpCodes(context, ref);
      if (!mounted || ref.read(otpCodesVisibleProvider) != true) return;
    }
    final code = OtpGenerator.codeFor(
      otp.content.parameters,
      ref.read(otpClockProvider)(),
    );
    await _fill(item, QuickFillAction.otp, otpCode: code);
  }

  KeyEventResult _onKey(
    List<LoginItem> visible,
    OtpItem? Function(LoginItem) otpOf,
    KeyEvent event,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final alt = HardwareKeyboard.instance.isAltPressed;
    LoginItem? current() => visible.isEmpty
        ? null
        : visible[_selected.clamp(0, visible.length - 1)];
    if (key == LogicalKeyboardKey.escape) {
      unawaited(_controller.cancel());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      if (visible.isEmpty) return KeyEventResult.handled;
      final step = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      setState(
        () => _selected = (_selected + step).clamp(0, visible.length - 1),
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyK && alt) {
      final item = current();
      final otp = item == null ? null : otpOf(item);
      if (item != null && otp != null) unawaited(_fillOtp(item, otp));
      return KeyEventResult.handled;
    }
    final action = switch (key) {
      LogicalKeyboardKey.enter ||
      LogicalKeyboardKey.numpadEnter when !alt => QuickFillAction.both,
      LogicalKeyboardKey.keyU when alt => QuickFillAction.username,
      LogicalKeyboardKey.keyP when alt => QuickFillAction.password,
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    final item = current();
    if (item != null) unawaited(_fill(item, action));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final logins = ref.watch(loginsControllerProvider);
    final suffixes = ref.watch(publicSuffixListProvider).value;
    final otps = switch (ref.watch(otpsControllerProvider)) {
      OtpsLoaded(:final items) => items,
      _ => const <OtpItem>[],
    };
    OtpItem? otpOf(LoginItem item) => linkedTotpItem(otps, item.id);
    final target = widget.target;

    if (logins is! LoginsLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    _lastChoice ??= _controller.lastChoice(target, logins.items);
    return FutureBuilder<Uint8List?>(
      future: _lastChoice,
      builder: (context, snapshot) {
        final ranked = rankLogins(
          target: target,
          items: logins.items,
          suffixes: suffixes,
          lastChoiceId: snapshot.data,
        );
        final query = foldForSearch(_query.text.trim());
        final searchText = {
          for (final login in logins.indexed) login.item: login.searchText,
        };
        bool shown(LoginItem item) =>
            query.isEmpty || (searchText[item] ?? '').contains(query);
        final suggested = ranked.suggested.where(shown).toList();
        final others = ranked.others.where(shown).toList();
        final visible = [...suggested, ...others];
        final selected = visible.isEmpty
            ? -1
            : _selected.clamp(0, visible.length - 1);

        Widget row(LoginItem item, int index) => ListTile(
          selected: index == selected,
          leading: RecordAvatar(
            login: item.content,
            name: item.content.name,
            id: item.id,
          ),
          title: Text(item.content.name),
          subtitle: item.content.username.isEmpty
              ? null
              : KkRowSubtitle(item.content.username),
          trailing: index == selected
              ? const Icon(Icons.keyboard_return_rounded)
              : null,
          onTap: () => unawaited(_fill(item, QuickFillAction.both)),
        );

        final current = selected < 0 ? null : visible[selected];
        final currentOtp = current == null ? null : otpOf(current);
        return Focus(
          onKeyEvent: (_, event) => _onKey(visible, otpOf, event),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.quickFillTitle(_displayName(target)),
                  style: theme.textTheme.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  switch (target.frame) {
                    final frame? => frame.origin.serialized,
                    null => '${target.exeName} · “${target.title}”',
                  },
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (target.isBrowser && target.frame == null) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.quickFillGuessNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _query,
                  focusNode: _focus,
                  autofocus: true,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: l10n.vaultSearch,
                  ),
                  onChanged: (_) => setState(() => _selected = 0),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: visible.isEmpty
                      ? Center(
                          child: Text(
                            logins.items.isEmpty
                                ? l10n.quickFillEmpty
                                : l10n.quickFillNoMatch,
                          ),
                        )
                      : ListView(
                          children: [
                            if (suggested.isNotEmpty) ...[
                              _Label(l10n.quickFillSuggested),
                              for (var i = 0; i < suggested.length; i++)
                                row(suggested[i], i),
                            ],
                            if (others.isNotEmpty) ...[
                              _Label(l10n.quickFillAll),
                              for (var i = 0; i < others.length; i++)
                                row(others[i], suggested.length + i),
                            ],
                          ],
                        ),
                ),
                const Divider(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    FilledButton(
                      onPressed: current == null
                          ? null
                          : () =>
                                unawaited(_fill(current, QuickFillAction.both)),
                      // Enter odaklı kutuya göre yazar (stepsFor).
                      child: Text(switch (widget.target.field) {
                        QuickFillField.password =>
                          '${l10n.quickFillPassword}  ↵',
                        QuickFillField.usernameOnly =>
                          '${l10n.quickFillUsername}  ↵',
                        _ => '${l10n.quickFillBoth}  ↵',
                      }),
                    ),
                    OutlinedButton(
                      onPressed:
                          current == null || current.content.username.isEmpty
                          ? null
                          : () => unawaited(
                              _fill(current, QuickFillAction.username),
                            ),
                      child: Text('${l10n.quickFillUsername}  Alt+U'),
                    ),
                    OutlinedButton(
                      onPressed:
                          current == null || current.content.password.isEmpty
                          ? null
                          : () => unawaited(
                              _fill(current, QuickFillAction.password),
                            ),
                      child: Text('${l10n.quickFillPassword}  Alt+P'),
                    ),
                    if (current != null && currentOtp != null)
                      OutlinedButton(
                        onPressed: () =>
                            unawaited(_fillOtp(current, currentOtp)),
                        child: Text('${l10n.quickFillOtp}  Alt+K'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );
}

class _Failure extends ConsumerWidget {
  const new({required this.reason});

  final TypeResult reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final message = switch (reason) {
      TypeResult.elevated => l10n.quickFillElevated,
      TypeResult.keysHeld => l10n.quickFillKeysHeld,
      TypeResult.blocked => l10n.quickFillBlocked,
      TypeResult.windowChanged || TypeResult.ok => l10n.quickFillWindowChanged,
    };
    void close() =>
        unawaited(ref.read(quickFillControllerProvider.notifier).cancel());
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): close,
        const SingleActivator(LogicalKeyboardKey.enter): close,
      },
      child: Focus(
        autofocus: true,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, size: 40),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(onPressed: close, child: Text(l10n.quickFillClose)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kutu görünmüyordu: kullanıcı kutuya tıklayıp kısayola yeniden basar.
/// Tıklama pencereyi kapatır; seçim [armedTimeout] boyunca bekler.
class _Armed extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shortcut =
        (ref.watch(desktopSettingsProvider).value?.hotkey ?? Hotkey.defaults)
            .label();
    void close() =>
        unawaited(ref.read(quickFillControllerProvider.notifier).cancel());
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
      child: Focus(
        autofocus: true,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.ads_click_rounded, size: 40),
              const SizedBox(height: 16),
              Text(l10n.quickFillArmed(shortcut), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: close,
                child: Text(l10n.quickFillClose),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
