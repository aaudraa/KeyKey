import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// Zen köprüsünün borusu: C++'a giden çağrılar ([api]) ve gelen olaylar.
/// Tasarım: `resources/docs/tarayici-eklentisi.md`.
final class BrowserLink implements BrowserEventsApi {
  new(this.api, {bool listen = true}) {
    if (listen) BrowserEventsApi.setUp(this);
  }

  final BrowserApi api;

  final _connections = StreamController<(int, bool)>.broadcast();
  final _messages = StreamController<(int, String)>.broadcast();

  /// (bağlantı, açık mı).
  Stream<(int, bool)> get connections => _connections.stream;

  /// (bağlantı, JSON).
  Stream<(int, String)> get messages => _messages.stream;

  @override
  void onConnection(int connection, bool open) =>
      _connections.add((connection, open));

  @override
  void onMessage(int connection, String message) =>
      _messages.add((connection, message));
}

/// `bootstrap` Windows'ta kurar; Android'de `null`.
final browserLinkProvider = Provider<BrowserLink?>((ref) => null);
