import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/features/authenticator/application/otp_visibility.dart';
import 'package:keykey/features/authenticator/presentation/confirm_identity.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Ek onay açıkken kodların yerine gösterilir: göz simgeli durum kartı,
/// açıklama ve "Kodları göster" (tasarım belgesi, "2FA").
class OtpGate extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        KkStatusCard(
          tone: KkTone.warn,
          icon: Icons.visibility_off_rounded,
          title: l10n.otpHiddenTitle,
          subtitle: l10n.otpHiddenBody,
          action: FilledButton.icon(
            onPressed: () => revealOtpCodes(context, ref),
            icon: const Icon(Icons.fingerprint_rounded),
            label: Text(l10n.otpReveal),
          ),
        ),
      ],
    );
  }
}

/// Kimliği doğrular ve doğrulanırsa kodları bu oturum için açar.
Future<void> revealOtpCodes(BuildContext context, WidgetRef ref) async {
  final confirmed = await confirmIdentity(context, ref);
  // Onay sürerken ekran kapandıysa veya kasa kilitlendiyse kodlar açılmaz;
  // yoksa bir sonraki açılışta onaysız görünürlerdi.
  if (!confirmed || !context.mounted) return;
  if (ref.read(vaultControllerProvider) is! VaultOpen) return;
  ref.read(otpRevealProvider.notifier).reveal();
}
