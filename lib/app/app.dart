import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/desktop_scope.dart';
import 'package:keykey/app/desktop_shortcuts.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_ambient.dart';
import 'package:keykey/app/ui/kk_motion.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/app/ui/window_frame_sync.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/features/autofill/application/save_editor.dart';
import 'package:keykey/features/autofill/presentation/quick_fill_overlay.dart';
import 'package:keykey/features/backup/application/auto_backup_controller.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/features/lock/presentation/auto_lock_scope.dart';
import 'package:keykey/features/settings/application/theme_controller.dart';
import 'package:keykey/features/sync/application/sync_controller.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

void _openSaveEditor(WidgetRef ref) {
  if (ref.read(vaultControllerProvider) is! VaultOpen) return;
  final request = ref.read(saveEditorProvider.notifier).take();
  if (request == null) return;
  final id = request.existingId;
  ref
      .read(routerProvider)
      .go(
        id == null
            ? AppRoutes.vaultNew
            : AppRoutes.vaultItemEdit(loginIdHex(id)),
        extra: request.draft,
      );
}

class KeyKeyApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kilitlenince açık bildirim kapanır; "Geri al" kilitten sonra basılamaz.
    ref
      ..listen(vaultControllerProvider, (_, next) {
        if (next is! VaultOpen) hideKkSnack();
      })
      // Otomatik yedek ve senkron yalnızca ana uygulamada çalışır; durumlarını
      // ayarlar okur.
      // Zen'in kaydetme şeridinden "Düzenle": pencere öne gelir, kasa
      // açıksa (değilse açılınca) kayıt ekranı taslakla açılır (Faz 9).
      ..listen(saveEditorProvider, (_, next) {
        if (next == null) return;
        unawaited(ref.read(desktopBridgeProvider)?.api.showMainWindow());
        _openSaveEditor(ref);
      })
      ..listen(vaultControllerProvider, (_, next) {
        if (next is! VaultOpen) return;
        // Kilit ekranının kendi yönlendirmesinden sonra.
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _openSaveEditor(ref),
        );
      })
      ..listen(autoBackupControllerProvider, (_, _) {})
      ..listen(syncControllerProvider, (_, _) {});
    // Windows'ta Fluent görünümü (resources/docs/windows-gorunumu.md).
    final fluent = ref.watch(platformCapabilitiesProvider).wideLayout;
    return MaterialApp.router(
      title: 'KeyKey',
      theme: fluent ? AppTheme.fluentLight : AppTheme.light,
      darkTheme: fluent ? AppTheme.fluentDark : AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        var app = KkAmbient(
          enabled: ref.watch(ambientMotionProvider),
          child: AutoLockScope(child: child ?? const SizedBox.shrink()),
        ) as Widget;
        // Kısayolla doldurmanın seçim ekranı (Windows).
        if (ref.watch(desktopBridgeProvider) != null) {
          app = DesktopScope(child: QuickFillOverlay(child: app));
        }
        // Klavye kısayolları yalnızca masaüstünde.
        return ref.watch(platformCapabilitiesProvider).wideLayout
            ? WindowFrameSync(child: DesktopShortcuts(child: app))
            : app;
      },
    );
  }
}
