import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/features/vault/application/logins_controller.dart';
import 'package:keykey/features/vault/application/password_report.dart';
import 'package:keykey/features/vault/data/login_repository.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';

/// Kasa sağlığı: parola raporundaki zayıf ve tekrar eden parolalardan bir
/// puan (tasarım belgesi, "Kasa sağlığı"). Yalnızca kasadaki kayıtlardan;
/// sızıntı denetimi burada çalışmaz, internete çıkılmaz.
@immutable
final class VaultHealth {
  const new({
    required this.total,
    required this.weak,
    required this.reused,
    required this.score,
  });

  /// Çöpte olmayan, parolası boş olmayan kayıtlar.
  final int total;

  /// Zayıf ya da çok kısa parolalı kayıtlar.
  final int weak;

  /// Parolasını başka bir kayıtla paylaşan kayıtlar.
  final int reused;

  /// Sorunsuz kayıtların oranı, 0-100.
  final int score;

  /// 80 ve üstü iyi, 50-79 orta, altı kötü.
  KkTone get tone => switch (score) {
    >= 80 => KkTone.good,
    >= 50 => KkTone.warn,
    _ => KkTone.bad,
  };
}

/// [report] [items]'tan hesaplanmış olmalı. Parola yoksa `null`. Hem zayıf
/// hem tekrar eden kayıt puanda bir kez sayılır.
VaultHealth? vaultHealthOf(Iterable<LoginItem> items, PasswordReport report) {
  final total = items
      .where(
        (item) => !item.content.isTrashed && item.content.password.isNotEmpty,
      )
      .length;
  if (total == 0) return null;
  final weak = {for (final entry in report.weak) loginIdHex(entry.item.id)};
  final reused = {
    for (final group in report.reused)
      for (final item in group) loginIdHex(item.id),
  };
  final troubled = weak.union(reused).length;
  return VaultHealth(
    total: total,
    weak: weak.length,
    reused: reused.length,
    score: ((total - troubled) / total * 100).round(),
  );
}

/// Açık kasanın sağlığı; rapor hazır değilse ya da parola yoksa `null`.
final Provider<VaultHealth?> vaultHealthProvider =
    Provider.autoDispose<VaultHealth?>((ref) {
      final logins = ref.watch(loginsControllerProvider);
      final report = ref.watch(passwordReportProvider);
      if (logins is! LoginsLoaded || report == null) return null;
      return vaultHealthOf(logins.items, report);
    });
