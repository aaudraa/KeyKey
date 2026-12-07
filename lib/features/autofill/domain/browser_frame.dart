import 'package:flutter/foundation.dart' show immutable;
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/autofill/domain/domain_name.dart';

/// Bir sayfanın kökeni (`https://giris.github.com:8443`), eklentinin
/// `location.origin`'inden. Tasarım: `resources/docs/tarayici-eklentisi.md`.
@immutable
final class WebOrigin {
  const new _(this.scheme, this.host, this.port);

  /// Yalnızca `http` ve `https`, kullanıcı bilgisi, yol ve sorgu olmadan;
  /// alan adı küçük harfe ve punycode'a indirgenir. Uymazsa `null`.
  /// Tarayıcının `location.origin`'i zaten bu biçimdedir; indirgenmiş hâli
  /// gelenle birebir aynı değilse (sondaki nokta, IPv6, büyük harf) köken
  /// reddedilir: içerik betiği doldurmadan önce iki metni karşılaştırır,
  /// farklı olsalar hiçbir şey dolmazdı.
  static WebOrigin? parse(Object? value) {
    if (value is! String || value.length > 300) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      return null;
    }
    final host = DomainName.normalize(uri.host);
    if (host == null || DomainName.isIpAddress(host) && host.contains(':')) {
      return null;
    }
    final origin = WebOrigin._(uri.scheme, host, uri.hasPort ? uri.port : null);
    return origin.serialized == value ? origin : null;
  }

  final String scheme;
  final String host;
  final int? port;

  bool get isLocalhost => host == 'localhost' || host == '127.0.0.1';

  /// Öneri ve sorulmadan doldurma yalnızca şifreli sayfalara (ve geliştirme
  /// için yerel makineye).
  bool get isSecure => scheme == 'https' || isLocalhost;

  String get serialized => '$scheme://$host${port == null ? '' : ':$port'}';

  @override
  bool operator ==(Object other) =>
      other is WebOrigin &&
      other.scheme == scheme &&
      other.host == host &&
      other.port == port;

  @override
  int get hashCode => Object.hash(scheme, host, port);

  @override
  String toString() => serialized;
}

/// Eklentideki bir sekmenin bir çerçevesi: doldurma yalnızca oraya gider.
final class BrowserFrame {
  const new({
    required this.connection,
    required this.tabId,
    required this.frameId,
    required this.origin,
  });

  /// C++ boru sunucusunun bağlantı numarası.
  final int connection;
  final int tabId;
  final int frameId;
  final WebOrigin origin;

  /// Mesajdaki `tabId`, `frameId` ve `origin`; biri eksik ya da bozuksa
  /// `null`.
  static BrowserFrame? fromMessage(int connection, Map<String, Object?> json) {
    final tab = json['tabId'];
    final frame = json['frameId'];
    final origin = WebOrigin.parse(json['origin']);
    if (tab is! int || frame is! int || origin == null) return null;
    if (tab < 0 || frame < 0) return null;
    return BrowserFrame(
      connection: connection,
      tabId: tab,
      frameId: frame,
      origin: origin,
    );
  }

  Map<String, Object?> toMessage() => {
    'tabId': tabId,
    'frameId': frameId,
    'origin': origin.serialized,
  };
}

/// Eklentinin bildirdiği kutu türü; tanınmazsa bilinmiyor.
QuickFillField fieldFromMessage(Object? value) => switch (value) {
  'password' => QuickFillField.password,
  'usernameOnly' => QuickFillField.usernameOnly,
  'usernameAndPassword' => QuickFillField.usernameAndPassword,
  _ => QuickFillField.unknown,
};
