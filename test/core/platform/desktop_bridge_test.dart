import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

import '../../support/fake_desktop_api.dart';

void main() {
  test(
    'kısayol olayı hedefe çevrilir; tarayıcı dosya adından anlaşılır',
    () async {
      final bridge = DesktopBridge(FakeDesktopApi(), listen: false);
      final targets = bridge.hotkeys.take(2).toList();
      bridge
        ..onHotkey(
          QuickFillTargetInfo(
            exeName: 'zen.exe',
            title: 'GitHub — Zen',
            focusKnown: true,
            field: QuickFillField.unknown,
          ),
        )
        ..onHotkey(
          QuickFillTargetInfo(
            exeName: 'steam.exe',
            title: 'Steam',
            focusKnown: true,
            field: QuickFillField.unknown,
          ),
        );
      final list = await targets;
      expect(list[0].isBrowser, isTrue);
      expect(list[0].title, 'GitHub — Zen');
      expect(list[1].isBrowser, isFalse);
      expect(list[1].exeName, 'steam.exe');
    },
  );

  test('bildirim alanı olayları akışlara gider', () async {
    final bridge = DesktopBridge(FakeDesktopApi(), listen: false);
    final lock = bridge.lockRequested.first;
    final show = bridge.showRequested.first;
    final lost = bridge.focusLost.first;
    bridge
      ..onLockRequested()
      ..onShowRequested()
      ..onQuickFillFocusLost();
    await Future.wait([lock, show, lost]);
  });
}
