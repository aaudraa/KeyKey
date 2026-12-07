import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/core/platform/desktop_settings.dart';

void main() {
  test('varsayılanlar', () {
    const s = DesktopSettings();
    expect(s.hotkey, Hotkey.defaults);
    expect(s.quickFill, isTrue);
    expect(s.closeToTray, isTrue);
    expect(s.runAtStartup, isFalse);
    expect(s.typingSpeed, TypingSpeed.fast);
    expect(s.checkUpdates, isTrue);
    expect(s.lastUpdateCheck, isNull);
    expect(s.skippedVersion, isNull);
    expect(s.lock, DesktopLock.idle15);
  });

  test('JSON gidip gelir', () {
    final s = const DesktopSettings().copyWith(
      hotkey: const Hotkey(
        modifiers: Hotkey.win | Hotkey.shift,
        virtualKey: 0x4B,
      ),
      closeToTray: false,
      typingSpeed: TypingSpeed.slow,
      lastUpdateCheck: DateTime.utc(2026, 12, 7, 10),
      skippedVersion: '1.19.0',
      lock: DesktopLock.onHide,
    );
    final back = DesktopSettings.fromJson(s.toJson());
    expect(back.lock, DesktopLock.onHide);
    expect(back.hotkey, s.hotkey);
    expect(back.closeToTray, isFalse);
    expect(back.typingSpeed, TypingSpeed.slow);
    expect(back.lastUpdateCheck, DateTime.utc(2026, 12, 7, 10));
    expect(back.skippedVersion, '1.19.0');
  });

  test('bozuk alanlar varsayılana döner', () {
    final s = DesktopSettings.fromJson({
      'hotkey': 'bozuk',
      'quickFill': 3,
      'typingSpeed': 'uçarak',
      'lastUpdateCheck': 'dün',
      'lock': 'hiç',
    });
    expect(s.lock, DesktopLock.idle15);
    expect(s.hotkey, Hotkey.defaults);
    expect(s.quickFill, isTrue);
    expect(s.typingSpeed, TypingSpeed.fast);
    expect(s.lastUpdateCheck, isNull);
    expect(DesktopSettings.fromJson(null).hotkey, Hotkey.defaults);
  });

  test('izin verilen kısayollar', () {
    expect(Hotkey.defaults.label(), 'Ctrl+Shift+L');
    expect(Hotkey.defaults.isAllowed, isTrue);
    expect(
      const Hotkey(
        modifiers: Hotkey.ctrl | Hotkey.alt,
        virtualKey: 0x4B,
      ).isAllowed,
      isFalse,
    );
    expect(const Hotkey(modifiers: 0, virtualKey: 0x4B).isAllowed, isFalse);
    expect(
      const Hotkey(modifiers: Hotkey.shift, virtualKey: 0x4B).isAllowed,
      isFalse,
    );
    expect(
      const Hotkey(
        modifiers: Hotkey.win | Hotkey.shift,
        virtualKey: 0x70,
      ).isAllowed,
      isTrue,
    );
    expect(
      const Hotkey(
        modifiers: Hotkey.win | Hotkey.shift,
        virtualKey: 0x70,
      ).label(),
      'Win+Shift+F1',
    );
    expect(
      const Hotkey(modifiers: Hotkey.ctrl, virtualKey: 0x0D).isAllowed,
      isFalse,
    );
  });

  test('depo kaydeder ve okur, dosya yoksa varsayılan', () async {
    final dir = await Directory.systemTemp.createTemp('keykey-ayar');
    addTearDown(() => dir.delete(recursive: true));
    final store = DesktopSettingsStore(
      File('${dir.path}/desktop_settings.json'),
    );
    expect((await store.load()).quickFill, isTrue);
    await store.save(const DesktopSettings(quickFill: false));
    expect((await store.load()).quickFill, isFalse);
    await File('${dir.path}/desktop_settings.json').writeAsString('{bozuk');
    expect((await store.load()).quickFill, isTrue);
  });
}
