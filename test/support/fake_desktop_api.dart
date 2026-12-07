import 'dart:async';

import 'package:keykey/core/platform/platform_api.g.dart';

/// C++ köprüsünün sahtesi: çağrıları kaydeder.
final class FakeDesktopApi implements DesktopApi {
  final calls = <String>[];
  final typed = <TypeRequest>[];
  bool registerResult = true;
  bool packaged = false;
  bool runAtStartup = false;
  TypeResult typeResult = TypeResult.ok;

  /// Verilirse yazma bu tamamlanana kadar sürer (yazma sırasında kilit).
  Completer<TypeResult>? typeGate;

  @override
  Future<bool> registerHotkey(int modifiers, int virtualKey) async {
    calls.add('registerHotkey($modifiers,$virtualKey)');
    return registerResult;
  }

  @override
  Future<void> unregisterHotkey() async => calls.add('unregisterHotkey');

  @override
  Future<void> enterQuickFill() async => calls.add('enterQuickFill');

  @override
  Future<void> exitQuickFill() async => calls.add('exitQuickFill');

  @override
  Future<TypeResult> type(TypeRequest request) async {
    calls.add('type');
    typed.add(request);
    return await (typeGate?.future ?? Future.value(typeResult));
  }

  @override
  Future<void> setTrayTexts(String open, String lock, String quit) async =>
      calls.add('setTrayTexts');

  @override
  Future<void> setCloseToTray(bool enabled) async =>
      calls.add('setCloseToTray($enabled)');

  @override
  Future<void> setRunAtStartup(bool enabled) async {
    calls.add('setRunAtStartup($enabled)');
    runAtStartup = enabled;
  }

  @override
  Future<bool> isRunAtStartup() async => runAtStartup;

  @override
  Future<bool> isPackaged() async => packaged;

  @override
  Future<void> launchInstallerAndExit(String path) async =>
      calls.add('launchInstallerAndExit($path)');

  @override
  Future<void> quit() async => calls.add('quit');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
