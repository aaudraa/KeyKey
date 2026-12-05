import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_copy_icon.dart';
import 'package:keykey/app/ui/kk_snack.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/authenticator/application/otp_generator.dart';
import 'package:keykey/features/authenticator/application/otp_visibility.dart';
import 'package:keykey/features/authenticator/application/otps_controller.dart';
import 'package:keykey/features/authenticator/data/otp_parameters.dart';
import 'package:keykey/features/authenticator/data/otp_repository.dart';
import 'package:keykey/features/authenticator/presentation/otp_clock_builder.dart';
import 'package:keykey/features/authenticator/presentation/otp_display.dart';
import 'package:keykey/features/authenticator/presentation/otp_gate.dart';
import 'package:keykey/features/authenticator/presentation/otp_ring.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// [loginId] ile eşleştirilmiş, çöp kutusunda olmayan 2FA hesapları.
List<OtpItem> otpsLinkedTo(OtpsState state, Uint8List loginId) {
  if (state is! OtpsLoaded) return const [];
  return [
    for (final item in state.active)
      if (item.content.loginId case final id? when listEquals(id, loginId))
        item,
  ];
}

/// Parola kaydının ayrıntısında eşleşen 2FA hesabının kodu.
///
/// Dokununca kod kopyalanır. HOTP'de kod ancak istenince üretilir.
class LinkedOtpTile extends ConsumerStatefulWidget {
  const new({required this.item, super.key});

  final OtpItem item;

  @override
  ConsumerState<LinkedOtpTile> createState() => _LinkedOtpTileState();
}

class _LinkedOtpTileState extends ConsumerState<LinkedOtpTile> {
  String? _hotpCode;

  /// Kodun üretildiği andan sonraki parametreler. Hesap düzenlenirse kod
  /// artık geçersizdir ve gösterilmez.
  OtpParameters? _hotpShownFor;

  /// Kayda bağlı kod kopyalanınca hem kayıt hem 2FA hesabı son
  /// kullanılanlara girer.
  Future<bool> _copy(String code) {
    final item = widget.item;
    if (item.content.loginId case final loginId?) markUsed(ref, loginId);
    markUsed(ref, item.id, otp: true);
    return copySensitive(context, ref, code);
  }

  Future<void> _generate() async {
    // Sayaç en büyük değerde; artırılırsa eksiye taşardı.
    if (widget.item.content.parameters.counterExhausted) {
      kkSnackFor(context)(AppLocalizations.of(context).otpCounterExhausted);
      return;
    }
    try {
      final code = await ref
          .read(otpsControllerProvider.notifier)
          .nextHotpCode(widget.item);
      if (!mounted) return;
      final shownFor = switch (ref.read(otpsControllerProvider)) {
        OtpsLoaded(:final byId) => byId(widget.item.id)?.content.parameters,
        OtpsLoading() || OtpsFailed() => null,
      };
      setState(() {
        _hotpCode = code;
        _hotpShownFor = shownFor;
      });
    } on VaultLockedException {
      // Kasa kilitlendi, yönlendirme kilit ekranına gidiyor.
    } on OtpNotFoundException {
      // Hesap bu sırada silindi, ekran zaten güncellenecek.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final parameters = widget.item.content.parameters;
    final isTotp = parameters.isTimeBased;

    final visible = ref.watch(otpCodesVisibleProvider);
    if (visible == null) return const SizedBox.shrink();
    if (!visible) {
      return ListTile(
        title: Text(l10n.loginOtpCode, style: theme.textTheme.labelMedium),
        subtitle: Text(l10n.otpHiddenTitle),
        trailing: TextButton(
          onPressed: () => revealOtpCodes(context, ref),
          child: Text(l10n.otpReveal),
        ),
      );
    }

    return OtpClockBuilder(
      active: isTotp,
      builder: (context, now) {
        final code = isTotp
            ? OtpGenerator.codeFor(parameters, now)
            : _hotpShownFor == parameters
            ? _hotpCode
            : null;
        return ListTile(
          title: Text(
            l10n.loginOtpCode,
            style: theme.textTheme.labelMedium?.copyWith(
              fontSize: 13,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          subtitle: Semantics(
            label: code == null ? l10n.otpNoCode : spokenOtpCode(code),
            excludeSemantics: true,
            // Alan kutusunda büyük: 28/700, rakamlar eşit genişlikte
            // (tasarım belgesi, "Kayıt ayrıntısı").
            child: Text(
              formatOtpCode(code ?? '•' * parameters.digits),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          onTap: code == null ? null : () => _copy(code),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isTotp)
                OtpRing(
                  remaining: OtpGenerator.remaining(now, parameters.period!),
                  period: parameters.period!,
                  size: 36,
                )
              else
                IconButton(
                  tooltip: l10n.otpGenerate,
                  icon: const Icon(Icons.refresh),
                  onPressed: _generate,
                ),
              KkCopyIcon(
                tooltip: l10n.copyField(l10n.loginOtpCode),
                onCopy: code == null ? null : () => _copy(code),
              ),
            ],
          ),
        );
      },
    );
  }
}
