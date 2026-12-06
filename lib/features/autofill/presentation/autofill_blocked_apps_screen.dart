import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/app/ui/kk_group.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/core/platform/app_packages.dart';
import 'package:keykey/features/autofill/application/autofill_setup.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Ayarlar > Otomatik doldurma > Önerilmeyen uygulamalar: doldurma
/// penceresinde ya da öneriye uzun basınca "Bu uygulamada önerme" denen
/// uygulamalar. "Yeniden öner" uygulamayı listeden çıkarır.
class AutofillBlockedAppsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AutofillBlockedAppsScreen> createState() =>
      _AutofillBlockedAppsScreenState();
}

class _AutofillBlockedAppsScreenState
    extends ConsumerState<AutofillBlockedAppsScreen> {
  List<BlockedApp>? _apps;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    List<BlockedApp> apps;
    try {
      apps = await ref.read(autofillSetupBridgeProvider).blockedApps();
    } on Exception {
      apps = const [];
    }
    if (mounted) setState(() => _apps = apps);
  }

  Future<void> _unblock(BlockedApp app) async {
    try {
      await ref.read(autofillSetupBridgeProvider).unblockApp(app.packageName);
    } on Exception {
      // Liste yeniden okunur; çıkarılamadıysa satır yerinde kalır.
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final apps = _apps;
    return KkScaffold(
      appBar: kkAppBar(context, title: l10n.autofillBlockedTitle),
      body: switch (apps) {
        null => const Center(child: CircularProgressIndicator()),
        [] => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(l10n.autofillBlockedEmpty, textAlign: TextAlign.center),
          ),
        ),
        _ => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                l10n.autofillBlockedInfo,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 16),
            KkGroup(
              children: [
                for (final app in apps)
                  ListTile(
                    key: ValueKey(app.packageName),
                    leading: _AppIcon(app.packageName),
                    title: Text(app.label ?? app.packageName),
                    subtitle: app.label == null
                        ? null
                        : KkRowSubtitle(app.packageName),
                    trailing: TextButton(
                      onPressed: () => unawaited(_unblock(app)),
                      child: Text(l10n.autofillBlockedUnblock),
                    ),
                  ),
              ],
            ),
          ],
        ),
      },
    );
  }
}

/// Telefondaki uygulama simgesi; uygulama kaldırıldıysa genel simge.
class _AppIcon extends ConsumerWidget {
  const new(this.packageName);

  final String packageName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = ref.watch(appIconProvider(packageName)).value;
    if (icon == null) return const KkIconBox(icon: Icons.apps_rounded);
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      child: Image.memory(
        icon,
        width: 36,
        height: 36,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
    );
  }
}
