import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/desktop_sync.dart';
import 'package:keykey/features/settings/application/update_controller.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Windows: masaüstü ayarlarını uygular ([desktopSyncProvider]), güncelleme
/// denetimini başlatır ([updateControllerProvider]) ve bildirim alanı
/// menüsünün metinlerini uygulamanın diliyle verir; dil değişince yeniler.
class DesktopScope extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<DesktopScope> createState() => _DesktopScopeState();
}

class _DesktopScopeState extends ConsumerState<DesktopScope> {
  Locale? _trayLocale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    if (locale == _trayLocale) return;
    _trayLocale = locale;
    final api = ref.read(desktopBridgeProvider)?.api;
    unawaited(api?.setTrayTexts(l10n.trayOpen, l10n.trayLock, l10n.trayQuit));
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(desktopSyncProvider)
      ..watch(updateControllerProvider);
    return widget.child;
  }
}
