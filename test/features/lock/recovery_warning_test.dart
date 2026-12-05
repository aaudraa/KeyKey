import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_status_card.dart';
import 'package:keykey/features/lock/presentation/recovery_key_steps.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Kurtarma anahtarı uyarısı kötü durum renginde bir durum kartıdır
/// (tasarım belgesi, "Çizilmeyen ekranlar").
void main() {
  testWidgets('uyarı kırmızı tonlu durum kartı', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: RecoveryWarningCard(text: 'Bu anahtarı kimseyle paylaşma.'),
        ),
      ),
    );
    final card = tester.widget<KkStatusCard>(find.byType(KkStatusCard));
    expect(card.tone, KkTone.bad);
    expect(find.text('Bu anahtarı kimseyle paylaşma.'), findsOneWidget);
    expect(find.text('Önemli'), findsOneWidget);
  });
}
