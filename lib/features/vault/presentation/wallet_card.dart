import 'package:flutter/material.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_pressable.dart';
import 'package:keykey/app/ui/kk_split_view.dart';
import 'package:keykey/features/vault/data/card_number.dart';
import 'package:keykey/features/vault/data/vault_record_repository.dart';
import 'package:keykey/features/vault/presentation/login_ids.dart';

/// Kasa'daki küçük kart yüzü: 236×140, köşe 22, kartın renginden degrade,
/// beyaz yazı. Sol üstte ad, sağ üstte çip; altta son dört hane ve son
/// kullanma (tasarım belgesi, "Kart yüzü"). Dokununca ayrıntı açılır.
class WalletCard extends StatelessWidget {
  const new({required this.item, super.key});

  static const double width = 236;
  static const double height = 140;

  final CardItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = item.content;
    final tone = itemToneOf(itemColorFor(item.id), theme.brightness);
    const ink = Colors.white;
    final digits = content.number.isEmpty
        ? null
        : '•••• ${lastFour(content.number)}';
    final expiry = content.expiry?.format();
    final name = content.displayName;
    void open() => kkOpenItem(context, AppRoutes.cardItem(loginIdHex(item.id)));
    return Semantics(
      button: true,
      label: [name, ?digits, ?expiry].join(', '),
      excludeSemantics: true,
      onTap: open,
      child: KkPressable(
        child: SizedBox(
          width: width,
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.circular(22)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [tone.faceStart, tone.faceEnd],
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: const BorderRadius.all(Radius.circular(22)),
                onTap: open,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const _Chip(),
                        ],
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          // Büyük yazıda numara küçülür, son kullanma kesilmez.
                          Expanded(
                            child: digits == null
                                ? const SizedBox.shrink()
                                : FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      digits,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: ink,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                            letterSpacing: 1.2,
                                          ),
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 8),
                          if (expiry != null)
                            Text(
                              expiry,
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
      ),
    );
  }
}

/// Altın renkli kart çipi.
class _Chip extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(6)),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF1D38A), Color(0xFFC99A3B)],
      ),
    ),
    child: SizedBox(width: 34, height: 26),
  );
}
