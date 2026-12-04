import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/glass_nav_bar.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_metrics.dart';

/// Yeni düzendeki dört sekme.
const _items = [
  GlassNavItem(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    label: 'Ana sayfa',
  ),
  GlassNavItem(
    icon: Icons.lock_outline,
    selectedIcon: Icons.lock,
    label: 'Kasa',
  ),
  GlassNavItem(
    icon: Icons.shield_outlined,
    selectedIcon: Icons.shield,
    label: '2FA',
  ),
  GlassNavItem(
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    label: 'Ayarlar',
  ),
];

Widget _host({
  List<GlassNavItem> items = _items,
  int selected = 0,
  ValueChanged<int>? onSelected,
  VoidCallback? onAdd,
  bool addOpen = false,
  ThemeData? theme,
  double textScale = 1,
  bool disableAnimations = false,
  Axis axis = Axis.horizontal,
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      child: child!,
    ),
    home: KkScaffold(
      extendBody: true,
      body: ListView(children: [for (var i = 0; i < 40; i++) Text('Satır $i')]),
      bottomNavigationBar: GlassNavBar(
        selectedIndex: selected,
        onSelected: onSelected ?? (_) {},
        items: items,
        onAdd: onAdd ?? () {},
        addOpen: addOpen,
        addLabel: 'Ekle',
        closeLabel: 'Kapat',
        axis: axis,
      ),
    ),
  );
}

class _Switcher extends StatefulWidget {
  const new();

  @override
  State<_Switcher> createState() => _SwitcherState();
}

class _SwitcherState extends State<_Switcher> {
  int selected = 0;

  @override
  Widget build(BuildContext context) => _host(
    selected: selected,
    onSelected: (i) => setState(() => selected = i),
    disableAnimations: true,
  );
}

void main() {
  testWidgets('beş yuva: dört sekme, ortada 44lük marka renginde "+"', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    final glass = AppTheme.light.extension<KkGlass>()!;
    final pill = find.byKey(GlassNavBar.pillKey);
    // Seçili ilk sekme dolu simgeyle çizilir.
    final slots = [
      for (final (i, item) in _items.indexed)
        tester.getCenter(find.byIcon(i == 0 ? item.selectedIcon : item.icon)),
    ];
    final add = tester.getCenter(find.byKey(GlassNavBar.addKey));
    expect(add.dx, closeTo(tester.getCenter(pill).dx, 1));
    expect(slots[1].dx, lessThan(add.dx));
    expect(slots[2].dx, greaterThan(add.dx));
    final circle = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byKey(GlassNavBar.addKey),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect((circle.decoration as BoxDecoration).color, glass.brand);
    expect(
      tester.getSize(
        find.descendant(
          of: find.byKey(GlassNavBar.addKey),
          matching: find.byType(DecoratedBox),
        ),
      ),
      const Size.square(KkMetrics.navPlus),
    );
    // Menüde yazı yok.
    expect(
      find.descendant(of: pill, matching: find.byType(Text)),
      findsNothing,
    );
  });

  testWidgets('hap ortada, ekrandan dar; altta 24 boşluk, 60 boy', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    final screen = tester.getRect(find.byType(Scaffold));
    final pill = tester.getRect(find.byKey(GlassNavBar.pillKey));
    expect(pill.height, KkMetrics.navHeight);
    expect(screen.bottom - pill.bottom, KkMetrics.navBottomGap);
    expect(pill.width, lessThan(screen.width - 32));
    expect(pill.center.dx, closeTo(screen.center.dx, 1));
  });

  testWidgets('her yuva en az 48×48, dokunma hedefleri adlı', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('uzun basınca ipucu sekmenin adını gösterir', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    await tester.longPress(find.byIcon(Icons.shield_outlined));
    await tester.pumpAndSettle();
    expect(find.text('2FA'), findsOneWidget);
  });

  testWidgets('ekran okuyucu sekme adını, sırasını ve "+" düğmesini okur', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host());
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ana sayfa\nTab 1 of 4')),
      matchesSemantics(
        label: 'Ana sayfa\nTab 1 of 4',
        isSelected: true,
        hasSelectedState: true,
        isButton: true,
        hasTapAction: true,
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('2FA\nTab 3 of 4'));
    expect(node.flagsCollection.isSelected, Tristate.isFalse);
    expect(find.bySemanticsLabel('Ekle'), findsOneWidget);

    await tester.pumpWidget(_host(addOpen: true));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Kapat'), findsOneWidget);
    expect(find.bySemanticsLabel('Ekle'), findsNothing);
    semantics.dispose();
  });

  testWidgets('sekme değişince mercek yeni yuvaya geçer', (tester) async {
    await tester.pumpWidget(const _Switcher());
    await tester.pumpAndSettle();
    Offset lens() => tester.getCenter(find.byKey(GlassNavBar.lensKey));
    expect(
      lens().dx,
      closeTo(tester.getCenter(find.byIcon(Icons.home_rounded)).dx, 1),
    );
    expect(
      tester.getSize(find.byKey(GlassNavBar.lensKey)),
      const Size(KkMetrics.navSlotWidth, KkMetrics.navSlotHeight),
    );

    await tester.tap(find.byIcon(Icons.settings_outlined));
    // Animasyonlar kapalı: tek karede yerinde.
    await tester.pump();
    expect(
      lens().dx,
      closeTo(tester.getCenter(find.byIcon(Icons.settings)).dx, 1),
    );
  });

  testWidgets('animasyon açıkken mercek yaylanarak kayar', (tester) async {
    var selected = 0;
    late StateSetter set;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return _host(selected: selected);
        },
      ),
    );
    await tester.pumpAndSettle();
    final start = tester.getCenter(find.byKey(GlassNavBar.lensKey)).dx;
    set(() => selected = 3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final mid = tester.getCenter(find.byKey(GlassNavBar.lensKey)).dx;
    expect(mid, greaterThan(start));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.byKey(GlassNavBar.lensKey)).dx,
      closeTo(tester.getCenter(find.byIcon(Icons.settings)).dx, 1),
    );
  });

  testWidgets('"+" onAdd çağırır, açıkken döner', (tester) async {
    var adds = 0;
    await tester.pumpWidget(_host(onAdd: () => adds++));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(GlassNavBar.addKey));
    expect(adds, 1);
    expect(
      tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
      0,
    );
    await tester.pumpWidget(_host(addOpen: true));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
      0.125,
    );
  });

  testWidgets('menü buzlu cam: menü dolgusu, bulanık', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    final glass = AppTheme.light.extension<KkGlass>()!;
    final pill = find.byKey(GlassNavBar.pillKey);
    expect(tester.widget<GlassSurface>(pill).fill, glass.navFill);
    expect(
      find.descendant(of: pill, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );
  });

  for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (360.0, 2.0)]) {
    testWidgets('${width.toInt()} dp, %${(scale * 100).toInt()} yazıda taşma '
        'yok, yuvalar 48de kalır', (tester) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(textScale: scale));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final pill = tester.getRect(find.byKey(GlassNavBar.pillKey));
      expect(pill.left, greaterThanOrEqualTo(0));
      expect(pill.right, lessThanOrEqualTo(width));
      expect(
        tester.getSize(find.byKey(GlassNavBar.addKey)).width,
        greaterThanOrEqualTo(48),
      );
    });
  }

  testWidgets('dikey hap: aynı sıra, yukarıdan aşağı', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(axis: Axis.vertical));
    await tester.pumpAndSettle();
    final pill = tester.getRect(find.byKey(GlassNavBar.pillKey));
    expect(pill.width, KkMetrics.navHeight);
    final home = tester.getCenter(find.byIcon(Icons.home_rounded));
    final add = tester.getCenter(find.byKey(GlassNavBar.addKey));
    final settings = tester.getCenter(find.byIcon(Icons.settings_outlined));
    expect(home.dy, lessThan(add.dy));
    expect(add.dy, lessThan(settings.dy));
    expect(home.dx, closeTo(add.dx, 1));
  });

  for (final (name, theme) in [
    ('açık', AppTheme.light),
    ('koyu', AppTheme.dark),
  ]) {
    test('$name temada soluk simge menü dolgusunda seçilir (≥ 3)', () {
      final glass = theme.extension<KkGlass>()!;
      final behind = Color.alphaBlend(glass.navFill, glass.ground);
      final icon = glass.muted.computeLuminance();
      final fill = behind.computeLuminance();
      final ratio =
          (math.max(icon, fill) + 0.05) / (math.min(icon, fill) + 0.05);
      expect(ratio, greaterThanOrEqualTo(3));
    });
  }
}
