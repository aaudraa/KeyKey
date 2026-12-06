import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_sheet.dart';
import 'package:keykey/features/autofill/application/autofill_bridge.dart';
import 'package:keykey/features/autofill/presentation/autofill_app.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Doldurma penceresinin altındaki "Bu uygulamada önerme" bağlantısı.
/// Onaylanınca KeyKey bu uygulamada (tarayıcıdaysa o tarayıcının bütün
/// sitelerinde) ne doldurmayı ne kaydetmeyi önerir; pencere kapanır.
/// Ayarlar > Otomatik doldurma > Önerilmeyen uygulamalar'dan geri açılır.
class AutofillBlockLink extends ConsumerWidget {
  const new({required this.target, super.key});

  final AutofillTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Center(
        child: TextButton(
          onPressed: () => unawaited(_confirm(context, ref)),
          child: Text(
            target.isWeb ? l10n.autofillBlockBrowser : l10n.autofillBlockApp,
          ),
        ),
      ),
    );
  }

  Future<void> _confirm(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    // Engellenen şey uygulamadır; tarayıcıda site adı değil tarayıcının adı.
    final name = target.appLabel ?? target.packageName;
    final bridge = ref.read(autofillBridgeProvider);
    final done = ref.read(autofillDoneProvider.notifier);
    final confirmed = await showKkConfirm(
      context,
      title: l10n.autofillBlockTitle(name),
      message: target.isWeb
          ? l10n.autofillBlockBrowserBody
          : l10n.autofillBlockBody,
      confirmLabel: l10n.autofillBlockConfirm,
      cancelLabel: l10n.autofillCancel,
    );
    if (!confirmed) return;
    done.markDone();
    try {
      await bridge.blockCurrentApp(notice: l10n.autofillBlockedNotice(name));
    } on Exception {
      // Liste yazılamadıysa boş kalmış pencere kapanır; öneri yerinde durur.
      await bridge.cancel();
    }
  }
}
