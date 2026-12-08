import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/app/ui/kk_switch.dart';
import 'package:keykey/app/web_page.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/desktop_settings.dart';
import 'package:keykey/core/platform/desktop_sync.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/autofill/application/browser_bridge.dart';
import 'package:keykey/features/autofill/presentation/hotkey_record_dialog.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Ayarlar → Otomatik doldurma (Windows): kısayolla doldurma, kısayol,
/// bildirim alanı, başlangıç, Zen eklentisi ve yazma hızı. Tasarım:
/// `resources/docs/masaustu-doldurma.md`, "Ayarlar → Otomatik doldurma
/// (Windows)".
class DesktopQuickFillSection extends ConsumerWidget {
  const new({super.key});

  Future<void> _change(
    WidgetRef ref,
    DesktopSettings Function(DesktopSettings) update,
  ) => ref.read(desktopSettingsProvider.notifier).change(update);

  Future<void> _recordHotkey(
    BuildContext context,
    WidgetRef ref,
    DesktopSettings settings,
  ) async {
    final l10n = AppLocalizations.of(context);
    final snack = kkSnackFor(context);
    final chosen = await showHotkeyRecordDialog(context, settings.hotkey);
    if (chosen == null || chosen == settings.hotkey) return;
    final api = ref.read(desktopBridgeProvider)?.api;
    if (settings.quickFill && api != null) {
      // Önce Windows'a sorulur; kaydedemezse eski kısayol geri alınır ve
      // ayar değişmez.
      if (!await api.registerHotkey(chosen.modifiers, chosen.virtualKey)) {
        await api.registerHotkey(
          settings.hotkey.modifiers,
          settings.hotkey.virtualKey,
        );
        snack(l10n.hotkeyRegisterFailed);
        return;
      }
    }
    await _change(ref, (s) => s.copyWith(hotkey: chosen));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final capabilities = ref.watch(platformCapabilitiesProvider);
    final settings = ref.watch(desktopSettingsProvider).value;
    final registered = ref.watch(desktopSyncProvider);
    final ready = settings != null;
    final browser = ref.watch(browserBridgeProvider);
    return KkSection(
      title: l10n.settingsGroupAutofill,
      children: [
        KkSwitchTile(
          infoTitle: l10n.desktopQuickFill,
          info: '${l10n.desktopQuickFillHelp}\n\n${l10n.desktopQuickFillNote}',
          secondary: const KkIconBox(icon: Icons.keyboard_rounded),
          title: Text(l10n.desktopQuickFill),
          value: settings?.quickFill ?? false,
          onChanged: !ready
              ? null
              : (value) => unawaited(
                  _change(ref, (s) => s.copyWith(quickFill: value)),
                ),
        ),
        ListTile(
          enabled: ready && settings.quickFill,
          leading: const KkIconBox(icon: Icons.keyboard_command_key_rounded),
          title: Text(l10n.desktopHotkey),
          // Dar pencerede ve büyük yazıda sığsın diye kısayol alt satırda.
          subtitle: KkRowSubtitle(
            registered == false && (settings?.quickFill ?? false)
                ? '${(settings?.hotkey ?? Hotkey.defaults).label()} · '
                      '${l10n.desktopHotkeyNotRegistered}'
                : (settings?.hotkey ?? Hotkey.defaults).label(),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: !ready
              ? null
              : () => unawaited(_recordHotkey(context, ref, settings)),
        ),
        KkSwitchTile(
          infoTitle: l10n.desktopCloseToTray,
          info: l10n.desktopCloseToTrayHelp,
          secondary: const KkIconBox(icon: Icons.move_down_rounded),
          title: Text(l10n.desktopCloseToTray),
          value: settings?.closeToTray ?? false,
          onChanged: !ready
              ? null
              : (value) => unawaited(
                  _change(ref, (s) => s.copyWith(closeToTray: value)),
                ),
        ),
        if (capabilities.runAtStartup)
          KkSwitchTile(
            infoTitle: l10n.desktopRunAtStartup,
            info: l10n.desktopRunAtStartupHelp,
            secondary: const KkIconBox(icon: Icons.power_settings_new_rounded),
            title: Text(l10n.desktopRunAtStartup),
            value: settings?.runAtStartup ?? false,
            onChanged: !ready
                ? null
                : (value) => unawaited(
                    _change(ref, (s) => s.copyWith(runAtStartup: value)),
                  ),
          ),
        // Kurulum dosyası sürümünde: eklentinin durumu ve kurulumu.
        if (browser.available)
          ListTile(
            leading: const KkIconBox(icon: Icons.extension_rounded),
            title: Text(l10n.zenExtension),
            subtitle: KkRowSubtitle(
              browser.connected
                  ? l10n.zenExtensionConnected(browser.extensionVersion ?? '?')
                  : l10n.zenExtensionNotConnected,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KkInfoButton(
                  title: l10n.zenExtension,
                  info: l10n.zenExtensionHelp,
                ),
                const Icon(Icons.open_in_new_rounded),
              ],
            ),
            onTap: () => unawaited(
              openWebPage(
                context,
                ref,
                Uri.parse('$keyKeyRepository/releases/latest'),
              ),
            ),
          ),
        // Kilitliyken öneriler: site, ad ve kullanıcı adı Windows'un
        // kullanıcıya bağlı şifrelemesiyle (proje sahibi, 2026-12-08).
        if (browser.available)
          KkSwitchTile(
            infoTitle: l10n.lockedSuggestions,
            info: l10n.lockedSuggestionsHelp,
            secondary: const KkIconBox(icon: Icons.lock_person_rounded),
            title: Text(l10n.lockedSuggestions),
            value: settings?.lockedSuggestions ?? false,
            onChanged: !ready
                ? null
                : (value) => unawaited(
                    _change(ref, (s) => s.copyWith(lockedSuggestions: value)),
                  ),
          ),
        KkSwitchTile(
          infoTitle: l10n.desktopSlowTyping,
          info: l10n.desktopSlowTypingHelp,
          secondary: const KkIconBox(icon: Icons.slow_motion_video_rounded),
          title: Text(l10n.desktopSlowTyping),
          value: settings?.typingSpeed == TypingSpeed.slow,
          onChanged: !ready
              ? null
              : (value) => unawaited(
                  _change(
                    ref,
                    (s) => s.copyWith(
                      typingSpeed: value ? TypingSpeed.slow : TypingSpeed.fast,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
