import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:keykey/app/router.dart';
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

/// Listeden bir kaydı ya da Kasa'dan bir listeyi açar. Geniş pencerede
/// açık bir ayrıntının yerine geçer (yığın büyümez; kapanınca liste kalır),
/// dar pencerede üstüne açılır.
Future<void> kkOpenItem(BuildContext context, String location) async {
  final router = GoRouter.of(context);
  final here = router.state.uri.path;
  // Açık olan kayda yeniden basmak bir şey değiştirmez; sayfa yeniden
  // kurulsa odak kaybolurdu.
  if (here == location) return;
  if (kkIsWide(context) && isItemLocation(here)) {
    unawaited(router.pushReplacement(location));
    return;
  }
  await router.push(location);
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
  final _listNode = FocusNode(debugLabel: 'kk-split-list', skipTraversal: true);
  final _detailNode = FocusNode(
    debugLabel: 'kk-split-detail',
    skipTraversal: true,
  );

  @override
  void dispose() {
    _listNode.dispose();
    _detailNode.dispose();
    super.dispose();
  }

  /// Fareyle bir bölmeye basılınca klavye odağı başka bölmedeyse bu bölmeye
  /// geçer; Tab buradan, baştan ilerler. Masaüstünde düğmeye ya da satıra
  /// tıklamak odağı taşımadığından Tab görünmez bir yerden devam ediyordu.
  void _claim(FocusNode pane) {
    final focused = FocusManager.instance.primaryFocus;
    if (focused == pane) return;
    if (focused != null && focused.ancestors.contains(pane)) return;
    pane.requestFocus();
  }

  Widget _pane(FocusNode node, Widget child) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _claim(node),
    child: Focus(
      focusNode: node,
      child: FocusTraversalGroup(child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!kkIsWide(context)) return widget.detail;
    return Actions(
      actions: {
        NextFocusIntent: _PaneTraversal<NextFocusIntent>(
          _listNode,
          _detailNode,
          forward: true,
        ),
        PreviousFocusIntent: _PaneTraversal<PreviousFocusIntent>(
          _listNode,
          _detailNode,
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
              child: _pane(_listNode, widget.list),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _pane(_detailNode, widget.detail)),
        ],
      ),
    );
  }
}

/// Tab ve Shift+Tab. Kayıt seçili değilken odak ayrıntı gezgininin boş
/// sayfasında kalır; Flutter Tab'ı oradan üst kapsama yollar, üst kapsam
/// yine bu boş sayfaya döndürür ve Tab hiçbir yere gitmez. Odak boş bir
/// kapsamdaysa Tab listeye geçer. Fareyle tıklanan bölmenin kendisi
/// odaktaysa Tab o bölmenin ilk (Shift+Tab'da son) öğesine gider.
final class _PaneTraversal<T extends Intent> extends Action<T> {
  new(this.listNode, this.detailNode, {required this.forward});

  final FocusNode listNode;
  final FocusNode detailNode;
  final bool forward;

  static bool _stuck(FocusNode? node) =>
      node is FocusScopeNode && node.traversalDescendants.isEmpty;

  /// Ekranda görünen bir öğe mi: gizli sekmelerin (zamanlayıcıları durur)
  /// ve boyutsuz öğelerin üstünden geçilir.
  static bool _visible(FocusNode node) {
    final context = node.context;
    return context != null &&
        context.mounted &&
        TickerMode.valuesOf(context).enabled &&
        !node.rect.isEmpty;
  }

  /// Bölmenin ilk (geriye giderken son) öğesine geçer. Ağaç sırası değil
  /// ekran sırası: üst çubuk (arama, Diğer işlemler) ağaçta listeden sonra
  /// geldiği için Tab onları hiç görmüyordu.
  bool _enter(FocusNode pane, {double? leftOf}) {
    final targets =
        pane.traversalDescendants
            .where(
              (node) =>
                  node is! FocusScopeNode &&
                  _visible(node) &&
                  (leftOf == null || node.rect.right <= leftOf + 1),
            )
            .toList()
          ..sort((a, b) {
            final byRow = a.rect.top.round().compareTo(b.rect.top.round());
            return byRow != 0 ? byRow : a.rect.left.compareTo(b.rect.left);
          });
    if (targets.isEmpty) return false;
    (forward ? targets.first : targets.last).requestFocus();
    return true;
  }

  @override
  Object? invoke(T intent) {
    final current = FocusManager.instance.primaryFocus;
    if ((current == listNode || current == detailNode) && _enter(current!)) {
      return null;
    }
    final fromList = current != null && current.ancestors.contains(listNode);
    if (current != null && !_stuck(current)) {
      forward ? current.nextFocus() : current.previousFocus();
      // Odak değişikliği sonraki mikro görevde uygulanır; boş bölmeye
      // gelinip gelinmediği hemen bilinmeli.
      FocusManager.instance.applyFocusChangesIfNeeded();
    }
    if (_stuck(FocusManager.instance.primaryFocus)) {
      // Listenin sonundan ileri gidilince boş bölme pencerenin sonu: Tab
      // başa, listenin solundaki yan menünün en üstüne döner. Başka yerden
      // gelindiyse listeye girer.
      final wrapped =
          forward &&
          fromList &&
          _enter(_window(listNode), leftOf: listNode.rect.left);
      if (!wrapped) _enter(listNode);
    }
    return null;
  }

  /// Bölmeyi içeren en dış kapsam: yan menü ve sekmenin içeriği.
  static FocusNode _window(FocusNode node) {
    final root = FocusManager.instance.rootScope;
    var outer = node;
    for (final ancestor in node.ancestors) {
      if (ancestor == root) break;
      if (ancestor is FocusScopeNode) outer = ancestor;
    }
    return outer;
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
