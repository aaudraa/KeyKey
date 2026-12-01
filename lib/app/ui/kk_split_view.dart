import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/ui/kk_backdrop.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/l10n/generated/app_localizations.dart';

/// Geniş pencere düzeninin eşiği (Material'in "expanded" genişliği).
const double kkWideBreakpoint = 840;

/// Geniş pencere mi: yalnızca masaüstünde (Windows) ve en az 840 dp. Android
/// tabletlerin düzeni değişmez. Pencere boyutu değişince yeniden kurulur.
bool kkIsWide(BuildContext context) =>
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(platformCapabilitiesProvider).wideLayout &&
    MediaQuery.sizeOf(context).width >= kkWideBreakpoint;

/// Listeden bir kaydı açar: geniş pencerede ayrıntı bölmesindekinin yerine
/// geçer (yığın büyümez), dar pencerede üstüne açılır.
Future<void> kkOpenItem(BuildContext context, String location) async {
  if (kkIsWide(context)) {
    context.go(location);
    return;
  }
  await context.push(location);
}

/// Geniş pencerede liste solda, ayrıntı ([detail], sekmenin iç gezgini)
/// sağda. Dar pencerede yalnızca [detail]: liste orada ilk sayfadır
/// ([KkListPage]). Tasarım: resources/docs/windows.md, "Geniş pencere".
class KkSplitView extends StatefulWidget {
  const new({required this.list, required this.detail, super.key});

  final Widget list;
  final Widget detail;

  /// Ayrıntı seçilmemişken sağdaki boş bölme (testler için).
  static const Key emptyDetailKey = ValueKey('kk-split-empty');

  /// Liste bölmesinin genişliği.
  static const double listWidth = 380;

  @override
  State<KkSplitView> createState() => _KkSplitViewState();
}

class _KkSplitViewState extends State<KkSplitView> {
  final _listNode = FocusNode(
    debugLabel: 'kk-split-list',
    skipTraversal: true,
    canRequestFocus: false,
  );

  @override
  void dispose() {
    _listNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kkIsWide(context)) return widget.detail;
    return Actions(
      actions: {
        NextFocusIntent: _PaneTraversal<NextFocusIntent>(
          _listNode,
          forward: true,
        ),
        PreviousFocusIntent: _PaneTraversal<PreviousFocusIntent>(
          _listNode,
          forward: false,
        ),
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: KkSplitView.listWidth,
            // Liste ile ayrıntı aynı sayfada; aynı kaydın avatarı iki yerde
            // olduğundan listedeki Hero kapalı.
            child: HeroMode(
              enabled: false,
              child: Focus(
                focusNode: _listNode,
                child: FocusTraversalGroup(child: widget.list),
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: FocusTraversalGroup(child: widget.detail)),
        ],
      ),
    );
  }
}

/// Tab ve Shift+Tab. Kayıt seçili değilken odak ayrıntı gezgininin boş
/// sayfasında kalır; Flutter Tab'ı oradan üst kapsama yollar, üst kapsam
/// yine bu boş sayfaya döndürür ve Tab hiçbir yere gitmez. Odak boş bir
/// kapsamdaysa Tab listeye geçer.
final class _PaneTraversal<T extends Intent> extends Action<T> {
  new(this.listNode, {required this.forward});

  final FocusNode listNode;
  final bool forward;

  static bool _stuck(FocusNode? node) =>
      node is FocusScopeNode && node.traversalDescendants.isEmpty;

  @override
  Object? invoke(T intent) {
    final current = FocusManager.instance.primaryFocus;
    if (current != null && !_stuck(current)) {
      forward ? current.nextFocus() : current.previousFocus();
    }
    if (_stuck(FocusManager.instance.primaryFocus)) {
      final targets = listNode.traversalDescendants
          .where((node) => node is! FocusScopeNode)
          .toList();
      if (targets.isNotEmpty) {
        (forward ? targets.first : targets.last).requestFocus();
      }
    }
    return null;
  }
}

/// Sekmenin ilk sayfası: dar pencerede liste, geniş pencerede (liste zaten
/// solda) "bir kayıt seç" bölmesi.
class KkListPage extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kkIsWide(context)) return child;
    final theme = Theme.of(context);
    // Zemin şart: öteki ekranlar gibi KkScaffold'un zemini olmadan yazı
    // saydam pencerenin üstünde okunmuyor.
    return KkScaffold(
      key: KkSplitView.emptyDetailKey,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.touch_app_outlined,
                size: 40,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                AppLocalizations.of(context).wideSelectItem,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
