import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Ana ekranların üst satırındaki kilit düğmesi: kasayı hemen kilitler.
class KkLockButton extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => KkCircleButton(
    icon: Icons.lock_outline_rounded,
    tooltip: AppLocalizations.of(context).settingsLockNow,
    onPressed: () => ref.read(vaultControllerProvider.notifier).lock(),
  );
}
