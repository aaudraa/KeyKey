import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/core/platform/app_packages.dart';
import 'package:keykey/features/autofill/application/autofill_setup.dart';
import 'package:keykey/features/autofill/presentation/autofill_blocked_apps_screen.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

import '../../support/fake_vault_service.dart';

void main() {
  Future<FakeAutofillSetup> pumpScreen(
    WidgetTester tester,
    List<BlockedApp> blocked,
  ) async {
    final setup = FakeAutofillSetup()..blocked.addAll(blocked);
    // Sahte simge resmi testler arasında önbellekte kalırsa sonraki testin
    // sonunda çözülüp testi bozuyor.
    addTearDown(() {
      imageCache
        ..clear()
        ..clearLiveImages();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          autofillSetupBridgeProvider.overrideWithValue(setup),
          appPackagesProvider.overrideWithValue(
            FakeAppPackages(installed: {'com.zhiliaoapp.musically'}),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AutofillBlockedAppsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return setup;
  }

  testWidgets('her satırda simge, ad ve yeniden öner düğmesi', (tester) async {
    await pumpScreen(tester, [
      BlockedApp(packageName: 'com.zhiliaoapp.musically', label: 'TikTok'),
      BlockedApp(packageName: 'org.example.app'),
    ]);

    expect(find.text('Önerilmeyen uygulamalar'), findsOneWidget);
    expect(find.text('TikTok'), findsOneWidget);
    // Adı okunamayan uygulamada paket adı.
    expect(find.text('org.example.app'), findsOneWidget);
    expect(find.text('Yeniden öner'), findsNWidgets(2));
    // Kurulu uygulamanın simgesi, kaldırılmışınki yerine genel simge.
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('yeniden öner listeden çıkarıyor, liste boşalınca söylüyor', (
    tester,
  ) async {
    final setup = await pumpScreen(tester, [
      BlockedApp(packageName: 'com.zhiliaoapp.musically', label: 'TikTok'),
    ]);

    await tester.tap(find.text('Yeniden öner'));
    await tester.pumpAndSettle();

    expect(setup.blocked, isEmpty);
    expect(find.text('TikTok'), findsNothing);
    expect(find.text('Bütün uygulamalarda öneriliyor.'), findsOneWidget);
  });

  testWidgets('boş listede yalnızca açıklama', (tester) async {
    await pumpScreen(tester, const []);

    expect(find.text('Bütün uygulamalarda öneriliyor.'), findsOneWidget);
    expect(find.text('Yeniden öner'), findsNothing);
  });
}
