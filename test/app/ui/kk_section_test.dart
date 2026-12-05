import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/app/ui/kk_palette.dart';
import 'package:keykey/app/ui/kk_section.dart';

void main() {
  testWidgets('grup tek cam kart, satırlar 56 dp, simge kutusu okunmaz', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: [
              KkSection(
                title: 'Güvenlik',
                children: [
                  ListTile(
                    key: const Key('satir'),
                    leading: const KkIconBox(icon: Icons.lock_rounded),
                    title: const Text('Otomatik kilit'),
                    onTap: () {},
                  ),
                  const ListTile(title: Text('Parmak izi')),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Güvenlik'), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('satir'))).height, 56);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(Divider), findsOneWidget);
    expect(
      tester.getSemantics(find.byKey(const Key('satir'))).label,
      'Otomatik kilit',
    );
    handle.dispose();
  });

  testWidgets('alt yazılı satırda yazılar dikeyde ortalı', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: const [
              KkSection(
                title: 'Yedek',
                children: [
                  ListTile(
                    key: Key('satir'),
                    leading: KkIconBox(icon: Icons.input_rounded),
                    title: Text('Yedekten geri yükle'),
                    subtitle: KkRowSubtitle('Bir yedek dosyası aç.'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byKey(const Key('satir')));
    final title = tester.getRect(find.text('Yedekten geri yükle'));
    final subtitle = tester.getRect(find.text('Bir yedek dosyası aç.'));
    expect(
      (title.top - row.top) - (row.bottom - subtitle.bottom),
      inInclusiveRange(-1.5, 1.5),
    );
  });

  testWidgets('simge 36lık yuvarlak köşeli karede; renk verilirse renkli', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Column(
            children: [
              KkIconBox(icon: Icons.lock_rounded),
              KkIconBox(icon: Icons.sync_rounded, color: KkItemColor.blue),
            ],
          ),
        ),
      ),
    );
    final glass = AppTheme.light.extension<KkGlass>()!;
    BoxDecoration decorationOf(IconData icon) =>
        tester
                .widget<DecoratedBox>(
                  find.ancestor(
                    of: find.byIcon(icon),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    expect(tester.getSize(find.byType(KkIconBox).first), const Size(36, 36));
    expect(decorationOf(Icons.lock_rounded).color, glass.surface2);
    expect(
      decorationOf(Icons.lock_rounded).borderRadius,
      BorderRadius.circular(10),
    );
    final blue = itemToneOf(KkItemColor.blue, Brightness.light);
    expect(decorationOf(Icons.sync_rounded).color, blue.bg);
    expect(tester.widget<Icon>(find.byIcon(Icons.sync_rounded)).color, blue.fg);
  });
}
