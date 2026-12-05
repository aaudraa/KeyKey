import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/features/vault/data/card_content.dart';
import 'package:keykey/features/vault/data/card_number.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Kart ayrıntısının başındaki kart görünümü: marka, gizli numara, kart
/// sahibi ve son kullanma. Numaranın yalnızca son grubu görünür. Zemin
/// kartın renginde bir degrade, yazılar beyaz (tasarım belgesi, "Renkler").
class CardFace extends StatelessWidget {
  const new({
    required this.id,
    required this.content,
    required this.now,
    super.key,
  });

  /// Kartın kimliği; rengi buradan seçilir.
  final Uint8List id;
  final CardContent content;

  /// Süresi geçmiş mi diye bakılan an.
  final DateTime now;

  /// Kredi kartı oranı (ISO/IEC 7810 ID-1).
  static const double aspectRatio = 85.60 / 53.98;

  static const double maxWidth = 380;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tone = itemToneOf(itemColorFor(id), theme.brightness);
    const ink = Colors.white;
    final expiry = content.expiry;
    final expired = expiry != null && expiry.isExpiredAt(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            // Geniş ekranda da cüzdandaki kart boyunda kalır.
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.circular(22)),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [tone.faceStart, tone.faceEnd],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.credit_card_rounded, color: ink),
                          const Spacer(),
                          if (content.cardBrand case final brand?)
                            Text(
                              brand.label,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                      const Spacer(),
                      if (content.number.isNotEmpty)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            maskCardNumber(content.number),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: ink,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              content.cardholder,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: ink,
                              ),
                            ),
                          ),
                          if (expiry != null)
                            Text(
                              expiry.format(),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: ink,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (expired)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.event_busy_rounded,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.cardExpired,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
