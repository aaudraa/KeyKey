import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/ui/kk_glass.dart';
import 'package:keykey/core/platform/window_frame.dart';

/// Windows'ta başlık çubuğunu uygulamanın zeminiyle aynı renge boyar; tema
/// değişince yeniden. Tasarım: `resources/docs/windows-gorunumu.md`,
/// "Pencere".
class WindowFrameSync extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<WindowFrameSync> createState() => _WindowFrameSyncState();
}

class _WindowFrameSyncState extends ConsumerState<WindowFrameSync> {
  ({Color caption, Color text, bool dark})? _sent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = Theme.of(context);
    final colors = (
      caption: KkGlass.of(context).ground,
      text: theme.colorScheme.onSurface,
      dark: theme.brightness == Brightness.dark,
    );
    if (colors == _sent) return;
    _sent = colors;
    final frame = ref.read(windowFrameProvider);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => frame.setColors(
        caption: colors.caption,
        text: colors.text,
        dark: colors.dark,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
