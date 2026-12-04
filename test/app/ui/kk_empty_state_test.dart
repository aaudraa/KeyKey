import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/app/ui/kk_empty_state.dart';

void main() {
  testWidgets('64lük dairede simge, başlık 20/700, tek ana düğme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: KkEmptyState(
            icon: Icons.key_rounded,
            title: 'Henüz parola yok',
            body: 'İlk parolanı ekle.',
            action: FilledButton(onPressed: () {}, child: const Text('Ekle')),
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byKey(KkEmptyState.circleKey)),
      const Size(64, 64),
    );
    final title = tester.widget<Text>(find.text('Henüz parola yok'));
    expect(title.style?.fontSize, 20);
    expect(title.style?.fontWeight, FontWeight.w700);
    expect(find.byType(FilledButton), findsOneWidget);
  });
}
