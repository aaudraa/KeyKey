import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/features/vault/application/recent_records_controller.dart';

/// Kaydın ayrıntısı ekrana gelince onu son kullanılanların başına alır.
/// Ayrıntıdaki kopyalama ve site açma da bu açılışla sayılmış olur.
class MarkUsedOnOpen extends ConsumerStatefulWidget {
  const new({required this.id, required this.child, super.key});

  final Uint8List id;
  final Widget child;

  @override
  ConsumerState<MarkUsedOnOpen> createState() => _MarkUsedOnOpenState();
}

class _MarkUsedOnOpenState extends ConsumerState<MarkUsedOnOpen> {
  @override
  void initState() {
    super.initState();
    _mark();
  }

  @override
  void didUpdateWidget(MarkUsedOnOpen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.id, widget.id)) _mark();
  }

  /// Sağlayıcı kurulum sırasında değiştirilemez; kare bitince işaretlenir.
  void _mark() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) markUsed(ref, widget.id);
  });

  @override
  Widget build(BuildContext context) => widget.child;
}
