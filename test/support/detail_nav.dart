import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/vault/presentation/detail_action_bar.dart';

/// Kayıt ayrıntısında [target] alttaki eylem çubuğunun düğmelerinin
/// arkasında kalıyorsa liste kaydırılır; kullanıcı da kaydırarak ulaşır.
Future<void> showAboveDetailBar(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
  final buttons = find.descendant(
    of: find.byType(DetailActionBar),
    matching: find.bySubtype<ButtonStyleButton>(),
  );
  if (buttons.evaluate().isEmpty) return;
  final barTop = tester.getTopLeft(buttons.first).dy;
  final bottom = tester.getBottomLeft(target.first).dy;
  if (bottom <= barTop) return;
  final position = tester
      .state<ScrollableState>(
        find
            .ancestor(of: target.first, matching: find.byType(Scrollable))
            .first,
      )
      .position;
  position.jumpTo(position.pixels + bottom - barTop + 16);
  await tester.pumpAndSettle();
}
