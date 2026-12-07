import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:keykey/app/ui/kk_sheet.dart';
import 'package:keykey/core/platform/desktop_settings.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Kısayol kayıt penceresi (Windows'ta ortada iletişim kutusu): basılan
/// bileşimi gösterir, izin verilmeyen bileşimde nedenini yazar. Kaydedilirse
/// yeni kısayol, vazgeçilirse `null`.
Future<Hotkey?> showHotkeyRecordDialog(BuildContext context, Hotkey current) =>
    showKkSheet<Hotkey>(
      context,
      builder: (_) => _HotkeyRecordDialog(current: current),
    );

/// Flutter'ın mantıksal tuşundan Windows'un sanal tuş kodu: harf, rakam,
/// F1-F12. Başka tuşta `null`.
int? virtualKeyOf(LogicalKeyboardKey key) {
  final id = key.keyId;
  if (id >= 0x61 && id <= 0x7A) return id - 0x20;
  if (id >= 0x30 && id <= 0x39) return id;
  final function = _functionKeys.indexOf(key);
  return function < 0 ? null : 0x70 + function;
}

const List<LogicalKeyboardKey> _functionKeys = [
  LogicalKeyboardKey.f1,
  LogicalKeyboardKey.f2,
  LogicalKeyboardKey.f3,
  LogicalKeyboardKey.f4,
  LogicalKeyboardKey.f5,
  LogicalKeyboardKey.f6,
  LogicalKeyboardKey.f7,
  LogicalKeyboardKey.f8,
  LogicalKeyboardKey.f9,
  LogicalKeyboardKey.f10,
  LogicalKeyboardKey.f11,
  LogicalKeyboardKey.f12,
];

class _HotkeyRecordDialog extends StatefulWidget {
  const new({required this.current});

  final Hotkey current;

  @override
  State<_HotkeyRecordDialog> createState() => _HotkeyRecordDialogState();
}

class _HotkeyRecordDialogState extends State<_HotkeyRecordDialog> {
  late Hotkey _pressed = widget.current;

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final modifiers =
        (keyboard.isAltPressed ? Hotkey.alt : 0) |
        (keyboard.isControlPressed ? Hotkey.ctrl : 0) |
        (keyboard.isShiftPressed ? Hotkey.shift : 0) |
        (keyboard.isMetaPressed ? Hotkey.win : 0);
    // Değiştiricisiz Esc pencereyi kapatır.
    if (modifiers == 0 && event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    final virtualKey = virtualKeyOf(event.logicalKey);
    if (virtualKey == null) return KeyEventResult.handled;
    setState(
      () => _pressed = Hotkey(modifiers: modifiers, virtualKey: virtualKey),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final allowed = _pressed.isAllowed;
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.hotkeyRecordTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(l10n.hotkeyRecordPrompt),
            const SizedBox(height: 20),
            Center(
              child: Text(
                _pressed.label(),
                style: theme.textTheme.headlineSmall,
              ),
            ),
            if (!allowed) ...[
              const SizedBox(height: 12),
              Text(
                l10n.hotkeyNotAllowed,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.hotkeyCancel),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: allowed
                      ? () => Navigator.of(context).pop(_pressed)
                      : null,
                  child: Text(l10n.hotkeySave),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
