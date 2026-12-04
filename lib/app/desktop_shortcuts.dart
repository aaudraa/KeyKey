import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/router.dart';
import 'package:keykey/app/ui/kk_motion.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';

/// Bir ekranın klavyeden çağrılabilen komutları.
final class DesktopCommands {
  const new({
    this.search,
    this.copyPassword,
    this.copyUsername,
    this.add,
    this.dismiss,
  });

  /// Ctrl+F: arama kutusuna odaklan.
  final VoidCallback? search;

  /// Ctrl+C: seçili kaydın parolasını korunan panoya kopyala.
  final VoidCallback? copyPassword;

  /// Ctrl+B: seçili kaydın kullanıcı adını korunan panoya kopyala.
  final VoidCallback? copyUsername;

  /// Ctrl+N, Ana sayfa ve Kasa özetinde: "+" panelini aç.
  final VoidCallback? add;

  /// Esc, gezginden önce: açık "+" panelini kapat.
  final VoidCallback? dismiss;
}

/// Ekranın komutlarını kaydeder. Kısayol, görünen ekranlardan (gizli
/// sekmeler ve üstü örtülen sayfalar görünmez) en son kaydolanın komutunu
/// çalıştırır: geniş pencerede liste ve ayrıntı birlikte görünür, arama
/// listenin, kopyalama ayrıntınındır.
class DesktopCommandScope extends StatefulWidget {
  const new({required this.commands, required this.child, super.key});

  final DesktopCommands commands;
  final Widget child;

  @override
  State<DesktopCommandScope> createState() => _DesktopCommandScopeState();
}

class _DesktopCommandScopeState extends State<DesktopCommandScope> {
  static final _scopes = <_DesktopCommandScopeState>[];

  @override
  void initState() {
    super.initState();
    _scopes.add(this);
  }

  @override
  void dispose() {
    _scopes.remove(this);
    super.dispose();
  }

  bool get _visible => mounted && TickerMode.valuesOf(context).enabled;

  /// Görünen ekranların en yenisinin [pick] ile seçilen komutu.
  static VoidCallback? find(VoidCallback? Function(DesktopCommands) pick) {
    for (final scope in _scopes.reversed) {
      final command = pick(scope.widget.commands);
      if (command != null && scope._visible) return command;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Masaüstü klavye kısayolları: Ctrl+F arama, Ctrl+N yeni kayıt, Ctrl+L
/// kilit, Esc geri, seçili kayıtta Ctrl+C parola ve Ctrl+B kullanıcı adı
/// (korunan panoyla). Metin kutusu odaktayken Ctrl+C ve Ctrl+B kutunundur.
/// Tasarım: resources/docs/windows.md, "Geniş pencere".
class DesktopShortcuts extends ConsumerWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.keyF, control: true): _Search(),
        SingleActivator(LogicalKeyboardKey.keyN, control: true): _NewItem(),
        SingleActivator(LogicalKeyboardKey.keyL, control: true): _Lock(),
        SingleActivator(LogicalKeyboardKey.escape): _Back(),
        SingleActivator(LogicalKeyboardKey.keyC, control: true):
            _CopyPassword(),
        SingleActivator(LogicalKeyboardKey.keyB, control: true):
            _CopyUsername(),
      },
      child: Actions(
        actions: {
          _Search: _CommandAction<_Search>((commands) => commands.search),
          _CopyPassword: _CommandAction<_CopyPassword>(
            (commands) => commands.copyPassword,
            outsideTextOnly: true,
          ),
          _CopyUsername: _CommandAction<_CopyUsername>(
            (commands) => commands.copyUsername,
            outsideTextOnly: true,
          ),
          _Lock: _LockAction(ref),
          _NewItem: _NewItemAction(ref),
          _Back: _BackAction(ref),
        },
        child: _FocusFollower(child: child),
      ),
    );
  }
}

/// Klavyeyle gezilirken odaktaki öğe ekranda görünür kalır. Flutter ileri
/// giderken yalnızca öğenin alt ucuna bakıyor; Tab sayfanın sonundan başa
/// dönünce ekran aşağıda kalıyor, odak görünmüyordu. En az kaydırmayla
/// gösterir: görünen öğede ekran oynamaz.
class _FocusFollower extends StatefulWidget {
  const new({required this.child});

  final Widget child;

  @override
  State<_FocusFollower> createState() => _FocusFollowerState();
}

class _FocusFollowerState extends State<_FocusFollower> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_follow);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_follow);
    super.dispose();
  }

  void _follow() {
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return;
    }
    final node = FocusManager.instance.primaryFocus;
    if (node == null || node is FocusScopeNode) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || node.context == null || !node.hasPrimaryFocus) return;
      final box = node.context!.findRenderObject();
      if (box == null || !box.attached) return;
      box.showOnScreen(
        duration: KkMotion.of(context, KkMotion.fast),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

final class _Search extends Intent {
  const new();
}

final class _NewItem extends Intent {
  const new();
}

final class _Lock extends Intent {
  const new();
}

final class _Back extends Intent {
  const new();
}

final class _CopyPassword extends Intent {
  const new();
}

final class _CopyUsername extends Intent {
  const new();
}

/// Odakta bir metin kutusu var mı.
bool _editingText() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>() !=
    null;

/// Görünen ekranın komutunu çalıştırır; komut yoksa tuş geçer (ör. metin
/// kutusunun kendi kopyalaması).
final class _CommandAction<T extends Intent> extends Action<T> {
  new(this._pick, {this.outsideTextOnly = false});

  final VoidCallback? Function(DesktopCommands) _pick;
  final bool outsideTextOnly;

  @override
  bool isEnabled(T intent) =>
      !(outsideTextOnly && _editingText()) &&
      _DesktopCommandScopeState.find(_pick) != null;

  @override
  Object? invoke(T intent) {
    _DesktopCommandScopeState.find(_pick)?.call();
    return null;
  }
}

final class _LockAction extends Action<_Lock> {
  new(this._ref);

  final WidgetRef _ref;

  @override
  bool isEnabled(_Lock intent) =>
      _ref.read(vaultControllerProvider) is VaultOpen;

  @override
  Object? invoke(_Lock intent) {
    _ref.read(vaultControllerProvider.notifier).lock();
    return null;
  }
}

/// Bulunulan listenin yeni kaydı; Ana sayfa ve Kasa özetinde "+" paneli.
/// Ayarlar'da, bir form açıkken ve kasa kapalıyken yok.
final class _NewItemAction extends Action<_NewItem> {
  new(this._ref);

  final WidgetRef _ref;

  /// Gidilecek form adresi; panel açılacaksa [_panel].
  static const _panel = '+';

  String? _target() {
    if (_ref.read(vaultControllerProvider) is! VaultOpen) return null;
    // `currentConfiguration.uri` push ile açılan formu göstermez (adres
    // ayrıntıda kalır); en üstteki eşleşmenin durumu formun adresini verir.
    final path = _ref.read(routerProvider).state.uri.path;
    // Açık bir form varken `go` formun "değişiklikler atılsın mı" sorusunu
    // atlar; yazılanlar sessizce giderdi.
    if (path.endsWith('/yeni') || path.endsWith('/duzenle')) return null;
    bool under(String root) => path == root || path.startsWith('$root/');
    if (under(AppRoutes.home) || path == AppRoutes.vault) return _panel;
    for (final sub in const ['parolalar', 'cop', 'rapor', 'kayit']) {
      if (under('${AppRoutes.vault}/$sub')) return AppRoutes.vaultNew;
    }
    if (under(AppRoutes.vault)) return _panel;
    for (final (tab, target) in const [
      (AppRoutes.cards, AppRoutes.cardNew),
      (AppRoutes.notes, AppRoutes.noteNew),
      (AppRoutes.authenticator, AppRoutes.authenticatorNew),
    ]) {
      if (under(tab)) return target;
    }
    return null;
  }

  @override
  bool isEnabled(_NewItem intent) => switch (_target()) {
    null => false,
    _panel => _DesktopCommandScopeState.find((c) => c.add) != null,
    _ => true,
  };

  @override
  Object? invoke(_NewItem intent) {
    switch (_target()) {
      case null:
        break;
      case _panel:
        _DesktopCommandScopeState.find((c) => c.add)?.call();
      case final target:
        _ref.read(routerProvider).go(target);
    }
    return null;
  }
}

/// Esc: odaktaki sayfanın gezgininde bir geri (kaydedilmemiş değişiklik
/// varsa sayfa sorar). Odak geri gidemeyen bir yerdeyse (geniş pencerede
/// liste ya da yan menü) görünen en içteki gezgin geri gider: ayrıntı
/// bölmesi kapanır.
final class _BackAction extends Action<_Back> {
  new(this._ref);

  final WidgetRef _ref;

  bool get _focusedCanPop => _navigator()?.canPop() ?? false;

  static VoidCallback? get _dismiss =>
      _DesktopCommandScopeState.find((c) => c.dismiss);

  @override
  bool isEnabled(_Back intent) =>
      _dismiss != null || _focusedCanPop || _ref.read(routerProvider).canPop();

  @override
  Object? invoke(_Back intent) {
    final dismiss = _dismiss;
    if (dismiss != null) {
      dismiss();
    } else if (_focusedCanPop) {
      _navigator()?.maybePop();
    } else {
      unawaited(_ref.read(routerProvider).routerDelegate.popRoute());
    }
    return null;
  }

  static NavigatorState? _navigator() {
    final context = FocusManager.instance.primaryFocus?.context;
    return context == null || !context.mounted
        ? null
        : Navigator.maybeOf(context);
  }
}
