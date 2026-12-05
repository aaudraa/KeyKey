import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/secret_field.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/core/platform/sensitive_clipboard.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

import '../support/fake_vault_service.dart';

void main() {
  testWidgets('arama kutusu 52 boyunda, ikinci yüzeyde hap', (tester) async {
    final search = TextEditingController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SecretField(
                controller: search,
                label: 'Ara',
                obscure: false,
                search: true,
              ),
            ),
          ),
        ),
      ),
    );
    final decoration = tester
        .widget<TextField>(find.byType(TextField))
        .decoration!;
    expect(decoration.filled, isTrue);
    expect(decoration.fillColor, AppTheme.light.extension<KkGlass>()!.surface2);
    expect(tester.getSize(find.byType(TextField)).height, 52);
  });

  // Son inceleme (2026-12-05): %200 yazıda kutu 52'de sabit kalıyor,
  // yazılan 20 boya sıkışıp kırpılıyor, ipucu kutunun üstüne taşıyordu.
  testWidgets('%200 yazıda arama kutusu büyür, yazı ve ipucu içinde kalır', (
    tester,
  ) async {
    final search = TextEditingController(text: 'github');
    addTearDown(search.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: Center(
                child: SecretField(
                  controller: search,
                  label: 'Kasada ara',
                  obscure: false,
                  search: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(TextField));
    final text = tester.getRect(find.byType(EditableText));
    final style = tester.widget<EditableText>(find.byType(EditableText)).style;
    final line =
        const TextScaler.linear(2).scale(style.fontSize!) *
        (style.height ?? 1.2);
    expect(text.height, greaterThanOrEqualTo(line - 1));
    expect(text.top, greaterThanOrEqualTo(box.top));
    expect(text.bottom, lessThanOrEqualTo(box.bottom));
    search.clear();
    await tester.pump();
    final hint = tester.getRect(find.text('Kasada ara'));
    expect(hint.top, greaterThanOrEqualTo(box.top));
    expect(hint.bottom, lessThanOrEqualTo(box.bottom));
  });

  late RecordingClipboard clipboard;
  late List<MethodCall> platformCalls;
  late TextEditingController controller;
  late List<String> changes;

  setUp(() {
    clipboard = RecordingClipboard();
    platformCalls = [];
    controller = TextEditingController(text: 'kapi kodu 4821');
    changes = [];
  });

  tearDown(() => controller.dispose());

  Future<void> pump(WidgetTester tester, {bool obscure = false}) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platformCalls.add(call);
        // Panoda metin var: "Yapıştır" da görünsün.
        if (call.method == 'Clipboard.hasStrings') {
          return {'value': true};
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sensitiveClipboardProvider.overrideWithValue(clipboard)],
        child: MaterialApp(
          locale: const Locale('tr'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SecretField(
                controller: controller,
                label: 'Not',
                obscure: obscure,
                initiallyVisible: obscure,
                onChanged: changes.add,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> selectAll(WidgetTester tester) async {
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tümünü seç'));
    await tester.pumpAndSettle();
  }

  Iterable<MethodCall> systemCopies() =>
      platformCalls.where((call) => call.method == 'Clipboard.setData');

  testWidgets('kopyala hassas panoya yazar, sistem panosuna yazmaz', (
    tester,
  ) async {
    await pump(tester);
    await selectAll(tester);

    await tester.tap(find.text('Kopyala'));
    await tester.pumpAndSettle();

    expect(clipboard.copied, ['kapi kodu 4821']);
    expect(systemCopies(), isEmpty);
    expect(controller.text, 'kapi kodu 4821');
    expect(
      find.text('Kopyalandı. Pano 30 saniye sonra temizlenecek.'),
      findsOneWidget,
    );
  });

  testWidgets('kes hassas panoya yazar ve metni siler', (tester) async {
    await pump(tester);
    await selectAll(tester);

    await tester.tap(find.text('Kes'));
    await tester.pumpAndSettle();

    expect(clipboard.copied, ['kapi kodu 4821']);
    expect(systemCopies(), isEmpty);
    expect(controller.text, isEmpty);
    expect(changes, ['']);
  });

  testWidgets('açılmış gizli kutuda da kopyalama hassas panodan geçer', (
    tester,
  ) async {
    await pump(tester, obscure: true);
    await selectAll(tester);

    await tester.tap(find.text('Kopyala'));
    await tester.pumpAndSettle();

    expect(clipboard.copied, ['kapi kodu 4821']);
    expect(systemCopies(), isEmpty);
  });

  Future<void> pressWithControl(
    WidgetTester tester,
    LogicalKeyboardKey key,
  ) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets('klavyeyle Ctrl+C hassas panoya yazar', (tester) async {
    // Bluetooth klavye, DeX ya da Chromebook.
    await pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
    await tester.pump();

    await pressWithControl(tester, LogicalKeyboardKey.keyC);

    expect(clipboard.copied, ['kapi kodu 4821']);
    expect(systemCopies(), isEmpty);
    expect(controller.text, 'kapi kodu 4821');
  });

  testWidgets('klavyeyle Ctrl+X hassas panoya yazar ve metni siler', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    controller.selection = const TextSelection(baseOffset: 5, extentOffset: 9);
    await tester.pump();

    await pressWithControl(tester, LogicalKeyboardKey.keyX);

    expect(clipboard.copied, ['kodu']);
    expect(systemCopies(), isEmpty);
    expect(controller.text, 'kapi  4821');
    expect(changes, ['kapi  4821']);
  });

  testWidgets('menüde metni başka uygulamaya gönderen düğme yok', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await pump(tester);
      await tester.longPress(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tümünü Seç'));
      await tester.pumpAndSettle();

      expect(find.text('Kopyala'), findsOneWidget);
      for (final label in ['Paylaş...', 'Ara', "Web'de Ara"]) {
        expect(find.text(label), findsNothing, reason: label);
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
