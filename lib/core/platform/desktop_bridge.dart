import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/autofill/domain/quick_fill_target.dart';

/// Windows masaüstü köprüsü: C++'a giden çağrılar ([api]) ve gelen olaylar.
/// Tasarım: `resources/docs/masaustu-doldurma.md`.
final class DesktopBridge implements DesktopEventsApi {
  new(this.api, {bool listen = true}) {
    if (listen) DesktopEventsApi.setUp(this);
  }

  final DesktopApi api;

  final _hotkeys = StreamController<QuickFillTarget>.broadcast();
  final _focusLost = StreamController<void>.broadcast();
  final _showRequested = StreamController<void>.broadcast();
  final _lockRequested = StreamController<void>.broadcast();
  final _windowHidden = StreamController<void>.broadcast();

  Stream<QuickFillTarget> get hotkeys => _hotkeys.stream;
  Stream<void> get focusLost => _focusLost.stream;
  Stream<void> get showRequested => _showRequested.stream;
  Stream<void> get lockRequested => _lockRequested.stream;

  /// Pencere gizlendi (X, küçültme, kısayol kipinin bitişi).
  Stream<void> get windowHidden => _windowHidden.stream;

  @override
  void onHotkey(QuickFillTargetInfo target) => _hotkeys.add(
    QuickFillTarget(
      exeName: target.exeName,
      title: target.title,
      isBrowser: browserExeNames.contains(target.exeName),
      focusKnown: target.focusKnown,
      field: target.field,
    ),
  );

  @override
  void onQuickFillFocusLost() => _focusLost.add(null);

  @override
  void onShowRequested() => _showRequested.add(null);

  @override
  void onLockRequested() => _lockRequested.add(null);

  @override
  void onWindowHidden() => _windowHidden.add(null);
}

/// `bootstrap` Windows'ta kurar; Android'de `null`.
final desktopBridgeProvider = Provider<DesktopBridge?>((ref) => null);
