import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/app/ui/kk_sheet.dart';

/// Onay penceresini açar; dönen fonksiyon o anki sonucu verir.
Future<bool? Function()> _openConfirm(
  WidgetTester tester, {
  ThemeData? theme,
}) async {
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Builder(
        builder: (context) {
          ctx = context;
          return const Scaffold();
        },
      ),
    ),
  );
  bool? result;
  unawaited(
    showKkConfirm(
      ctx,
      title: 'Silinsin mi?',
      message: 'Kayıt çöp kutusuna gider.',
      confirmLabel: 'Sil',
      cancelLabel: 'Vazgeç',
    ).then((value) => result = value),
  );
  await tester.pumpAndSettle();
  return () => result;
}

void main() {
  _fluentSheetTests();
  testWidgets('onay penceresi alttan açılır, onaylanınca true', (tester) async {
    bool? result;
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            ctx = context;
            return const Scaffold();
          },
        ),
      ),
    );
    unawaited(
      showKkConfirm(
        ctx,
        title: 'Silinsin mi?',
        message: 'Kayıt çöp kutusuna gider.',
        confirmLabel: 'Sil',
        cancelLabel: 'Vazgeç',
      ).then((value) => result = value),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Kayıt çöp kutusuna gider.'), findsOneWidget);
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('vazgeçilince false', (tester) async {
    bool? result;
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            ctx = context;
            return const Scaffold();
          },
        ),
      ),
    );
    unawaited(
      showKkConfirm(
        ctx,
        title: 'Silinsin mi?',
        message: 'm',
        confirmLabel: 'Sil',
        cancelLabel: 'Vazgeç',
      ).then((value) => result = value),
    );
    await tester.pumpAndSettle();
    // Onay tam genişlikte ana düğme, altında "Vazgeç" metin düğmesi.
    expect(find.widgetWithText(TextButton, 'Vazgeç'), findsOneWidget);
    expect(tester.widget<Text>(find.text('Silinsin mi?')).style?.fontSize, 20);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('dışına dokunup kapatınca false', (tester) async {
    final result = await _openConfirm(tester);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(result(), isFalse);
  });

  testWidgets('bölüm başlığı ve satırları tek kartta', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: KkSection(
            title: 'Güvenlik',
            children: [Text('Bir'), Text('İki')],
          ),
        ),
      ),
    );
    expect(find.text('Güvenlik'), findsOneWidget);
    expect(
      find.ancestor(of: find.text('Bir'), matching: find.byType(GlassSurface)),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: find.text('İki'), matching: find.byType(GlassSurface)),
      findsOneWidget,
    );
  });

  testWidgets('pencere dolu: arkası bulanık değil, görünmez', (tester) async {
    await _openConfirm(tester);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
    final surface = tester.widget<GlassSurface>(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(GlassSurface),
      ),
    );
    expect(surface.fill?.a, 1.0);
  });

  testWidgets('koyu temada pencere kartlardan bir ton açık', (tester) async {
    await _openConfirm(tester, theme: AppTheme.dark);
    final surface = tester.widget<GlassSurface>(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(GlassSurface),
      ),
    );
    expect(surface.fill, AppTheme.dark.extension<KkGlass>()!.raised);
  });

  testWidgets('animasyonlar kapalıyken pencere hemen yerinde', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Builder(
          builder: (context) {
            ctx = context;
            return const Scaffold();
          },
        ),
      ),
    );
    unawaited(
      showKkConfirm(
        ctx,
        title: 'Silinsin mi?',
        confirmLabel: 'Sil',
        cancelLabel: 'Vazgeç',
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Sil'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    final bottom = tester.getRect(find.text('Vazgeç')).bottom;
    expect(bottom, lessThan(600));
  });
}

/// Windows görünümünde alt pencere yerine ortada bir iletişim kutusu
/// (resources/docs/windows-gorunumu.md).
void _fluentSheetTests() {
  for (final expandable in [false, true]) {
    testWidgets('Windows: ortada pencere (expandable: $expandable)', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1200, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fluentLight,
          home: Builder(
            builder: (context) {
              ctx = context;
              return const Scaffold();
            },
          ),
        ),
      );
      unawaited(
        showKkSheet<void>(
          ctx,
          expandable: expandable,
          builder: (context) => expandable
              ? ListView(children: const [Text('İçerik')])
              : const Text('İçerik'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      final dialog = tester.getRect(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(dialog.width, lessThanOrEqualTo(560));
      expect(dialog.center.dx, 600);
      expect(find.text('İçerik'), findsOneWidget);
    });
  }
}
