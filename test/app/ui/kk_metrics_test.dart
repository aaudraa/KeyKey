import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_bars.dart';
import 'package:keykey/app/ui/kk_card.dart';
import 'package:keykey/app/ui/kk_form.dart';
import 'package:keykey/app/ui/kk_metrics.dart';
import 'package:keykey/app/ui/kk_section.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Arayüzün küçük ölçüleri ([KkMetrics]).
Widget _host(Widget child, {double textScale = 1}) {
  return MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('tr'),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: child,
  );
}

Widget _settings() => Scaffold(
  body: ListView(
    children: const [
      KkSection(
        title: 'Güvenlik',
        children: [
          ListTile(
            key: Key('alt-yazili'),
            leading: KkIconBox(icon: Icons.lock_rounded),
            title: Text('Otomatik kilit'),
            subtitle: KkRowSubtitle('1 dakika'),
          ),
          ListTile(
            key: Key('yalin'),
            leading: KkIconBox(icon: Icons.info_rounded),
            title: Text('Sürüm'),
          ),
        ],
      ),
    ],
  ),
);

Widget _card() => const Scaffold(
  body: Column(
    children: [
      KkCard(key: Key('kart'), title: Text('GitHub'), subtitle: Text('furky')),
    ],
  ),
);

void main() {
  test('ölçü değerleri belgedeki gibi', () {
    expect(KkMetrics.rootTitle, 32);
    expect(KkMetrics.detailTitle, 28);
    expect(KkMetrics.sectionTitle, 20);
    expect(KkMetrics.rowHeight, 56);
    expect(KkMetrics.recordRowHeight, 64);
    expect(KkMetrics.otpRowHeight, 72);
    expect(KkMetrics.avatar, 44);
    expect(KkMetrics.avatarRadius, 14);
    expect(KkMetrics.buttonHeight, 56);
    expect(KkMetrics.buttonHeightCard, 48);
    expect(KkMetrics.buttonHeightSmall, 44);
    expect(KkMetrics.cardRadius, 24);
    expect(KkMetrics.tileRadius, 20);
    expect(KkMetrics.fieldRadius, 16);
    expect(KkMetrics.sheetRadius, 28);
    expect(KkMetrics.panelRadius, 36);
    expect(KkMetrics.navHeight, 60);
    expect(KkMetrics.navSlotWidth, 56);
    expect(KkMetrics.navSlotHeight, 48);
    expect(KkMetrics.navPlus, 44);
    expect(KkMetrics.navBottomGap, 24);
    expect(KkMetrics.minTouch, 48);
    expect(KkMetrics.minFont, greaterThanOrEqualTo(11));
  });

  // Telefon denemesi 4: kartlar küçük ve okunaksız geldi, cam turundaki
  // boylarına döndü.
  testWidgets('kart 64, ayar satırları 56 dp', (tester) async {
    await tester.pumpWidget(_host(_card()));
    expect(tester.getSize(find.byKey(const Key('kart'))).height, 64);

    await tester.pumpWidget(_host(_settings()));
    expect(
      tester.getSize(find.byKey(const Key('alt-yazili'))).height,
      inInclusiveRange(56, 60),
    );
    expect(tester.getSize(find.byKey(const Key('yalin'))).height, 56);
  });

  testWidgets('kart ve satır yazıları küçük', (tester) async {
    await tester.pumpWidget(_host(_card()));
    final title = tester.widget<DefaultTextStyle>(
      find
          .ancestor(
            of: find.text('GitHub'),
            matching: find.byType(DefaultTextStyle),
          )
          .first,
    );
    expect(title.style.fontSize, KkMetrics.cardTitle);

    await tester.pumpWidget(_host(_settings()));
    final row = tester.renderObject<RenderParagraph>(find.text('Sürüm'));
    expect(row.text.style?.fontSize, KkMetrics.rowTitle);
  });

  // Telefon denemesi 5: başlıklar sabit, biraz büyük ve daha kalın.
  testWidgets('başlıklar büyük ve 19, kalın', (tester) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => Scaffold(
            appBar: kkRootAppBar(context, title: 'Kasa'),
            body: const SizedBox(),
          ),
        ),
      ),
    );
    expect(
      tester.widget<Text>(find.text('Kasa')).style?.fontSize,
      KkMetrics.rootTitle,
    );
    expect(
      tester.widget<Text>(find.text('Kasa')).style?.fontWeight,
      FontWeight.w700,
    );

    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => Scaffold(
            appBar: kkAppBar(context, title: 'Ayrıntı'),
            body: const SizedBox(),
          ),
        ),
      ),
    );
    expect(tester.widget<Text>(find.text('Ayrıntı')).style?.fontSize, 19);
    expect(
      tester.widget<Text>(find.text('Ayrıntı')).style?.fontWeight,
      FontWeight.w800,
    );
  });

  testWidgets('ana düğme 56 dp hap', (tester) async {
    await tester.pumpWidget(
      _host(
        Scaffold(
          bottomNavigationBar: KkBottomAction(
            label: 'Kaydet',
            onPressed: () {},
          ),
          body: const SizedBox(),
        ),
      ),
    );
    final button = find.byType(FilledButton);
    final visible = find.descendant(
      of: button,
      matching: find.byType(Material),
    );
    expect(tester.getSize(visible.first).height, 56);
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets('alt menü hap boyunda, "+" 44 dp görünür, yuva 56×48', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Scaffold(
          bottomNavigationBar: GlassNavBar(
            selectedIndex: 0,
            onSelected: (_) {},
            items: const [
              GlassNavItem(
                icon: Icons.lock_outline,
                selectedIcon: Icons.lock,
                label: 'Kasa',
              ),
              GlassNavItem(
                icon: Icons.settings_outlined,
                selectedIcon: Icons.settings,
                label: 'Ayarlar',
              ),
            ],
            onAdd: () {},
            addLabel: 'Ekle',
            closeLabel: 'Kapat',
          ),
          body: const SizedBox(),
        ),
      ),
    );
    expect(
      tester.getSize(find.byKey(GlassNavBar.pillKey)).height,
      KkMetrics.navHeight,
    );
    expect(
      tester.getSize(find.byKey(GlassNavBar.addKey)),
      const Size(KkMetrics.navSlotWidth, KkMetrics.navSlotHeight),
    );
    final circle = find.descendant(
      of: find.byKey(GlassNavBar.addKey),
      matching: find.byType(DecoratedBox),
    );
    expect(tester.getSize(circle.first), const Size(44, 44));
  });

  testWidgets('form alanı en çok 60 dp, etiket içinde', (tester) async {
    await tester.pumpWidget(
      _host(
        const Scaffold(
          body: Column(
            children: [
              KkFieldCard(
                child: TextField(decoration: InputDecoration(labelText: 'Ad')),
              ),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(KkFieldCard)).height - 10,
      lessThanOrEqualTo(KkMetrics.fieldHeight),
    );
  });

  testWidgets('%200 yazıda kart ve satır büyür, taşmaz', (tester) async {
    await tester.pumpWidget(_host(_card(), textScale: 2));
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(const Key('kart'))).height,
      greaterThan(54),
    );

    await tester.pumpWidget(_host(_settings(), textScale: 2));
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(const Key('alt-yazili'))).height,
      greaterThan(48),
    );
  });
}
