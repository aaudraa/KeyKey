import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Kasayı her ayarda hemen kilitleyen Windows olayları.
enum WindowEvent { sessionLocked, displayOff, suspend }

/// Windows'un kilit olayları. Android'de akış boştur.
abstract interface class WindowEvents {
  Stream<WindowEvent> get events;
}

/// Olay yok; Android ve testler.
final class NoWindowEvents implements WindowEvents {
  const new();

  @override
  Stream<WindowEvent> get events => const Stream.empty();
}

/// C++'ın gönderdiği olayları akışa çevirir.
final class PigeonWindowEvents implements WindowEvents, WindowEventsApi {
  new() {
    WindowEventsApi.setUp(this);
  }

  final _controller = StreamController<WindowEvent>.broadcast();

  @override
  Stream<WindowEvent> get events => _controller.stream;

  @override
  void onSessionLocked() => _controller.add(WindowEvent.sessionLocked);

  @override
  void onDisplayOff() => _controller.add(WindowEvent.displayOff);

  @override
  void onSuspend() => _controller.add(WindowEvent.suspend);
}

/// `bootstrap` Windows'ta doldurur.
final windowEventsProvider = Provider<WindowEvents>(
  (ref) => const NoWindowEvents(),
);
