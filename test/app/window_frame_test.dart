import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/app/theme.dart';
import 'package:keykey/core/platform/platform_capabilities.dart';
import 'package:keykey/core/platform/window_frame.dart';
import 'package:keykey/features/lock/application/vault_controller.dart';
import 'package:sodium/sodium_sumo.dart';

import '../support/fake_vault_service.dart';

/// Windows'un başlık çubuğu uygulamanın zeminiyle aynı renge boyanır.
/// Tasarım: resources/docs/windows-gorunumu.md, "Pencere".
void main() {
  late SodiumSumo sodium;

  setUpAll(() async => sodium = await SodiumSumoInit.init());

  Future<_FakeFrame> pump(
    WidgetTester tester, {
    required Brightness brightness,
    PlatformCapabilities capabilities = PlatformCapabilities.windows,
  }) async {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final frame = _FakeFrame();
    final service = FakeVaultService(sodium);
    await pumpKeyKey(
      tester,
      status: VaultOpen(service.newSession()),
      service: service,
      extraOverrides: [
        platformCapabilitiesProvider.overrideWithValue(capabilities),
        windowFrameProvider.overrideWithValue(frame),
      ],
    );
    return frame;
  }

  testWidgets('açık temada açık çubuk, koyu yazı', (tester) async {
    final frame = await pump(tester, brightness: Brightness.light);
    expect(frame.calls.last, (
      caption: KkFluentColors.ground,
      text: KkFluentColors.ink,
      dark: false,
    ));
  });

  testWidgets('tema koyuya dönünce çubuk da koyu', (tester) async {
    final frame = await pump(tester, brightness: Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(frame.calls.last, (
      caption: KkFluentColors.darkGround,
      text: KkFluentColors.darkInk,
      dark: true,
    ));
    // Aynı renk iki kez gönderilmez.
    final count = frame.calls.length;
    await tester.pump();
    expect(frame.calls, hasLength(count));
  });

  testWidgets('Android çerçeveye dokunmaz', (tester) async {
    final frame = await pump(
      tester,
      brightness: Brightness.dark,
      capabilities: PlatformCapabilities.android,
    );
    expect(frame.calls, isEmpty);
  });
}

final class _FakeFrame implements WindowFrame {
  final calls = <({Color caption, Color text, bool dark})>[];

  @override
  Future<void> setColors({
    required Color caption,
    required Color text,
    required bool dark,
  }) async => calls.add((caption: caption, text: text, dark: dark));
}
