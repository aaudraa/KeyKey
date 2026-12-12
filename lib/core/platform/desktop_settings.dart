import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Yazma hızı: harf kaçıran programlar için yavaş.
enum TypingSpeed {
  fast(Duration.zero),
  slow(Duration(milliseconds: 20));

  new(this.charDelay);

  final Duration charDelay;
}

/// Windows'ta otomatik kilit. Tasarım: `resources/docs/
/// tarayici-eklentisi.md`, "Bilgisayarda kilit".
enum DesktopLock {
  /// Varsayılan. Gizlenince "Arka planda kilitlenme" ayarı (kısayolla
  /// doldurmanın 2 dakikasıyla); pencere açıkken bilgisayar 5 dakika boşta
  /// kalınca.
  onHide(null),
  idle5(Duration(minutes: 5)),
  idle15(Duration(minutes: 15)),
  idle30(Duration(minutes: 30)),
  idle60(Duration(minutes: 60)),

  /// Yalnızca Windows oturumu kilitlenince (Win+L), ekran kapanınca ya da
  /// uykuda; gizlemek ve boşta kalmak kilitlemez. Chrome'un kendi parola
  /// yöneticisi gibi (proje sahibi, 2026-12-08).
  untilSystemLock(null);

  new(this.idleLimit);

  /// Bilgisayar bu kadar boşta kalınca kilitlenir; `null` ise [onHide] ya
  /// da [untilSystemLock].
  final Duration? idleLimit;
}

/// Genel kısayol: Windows'un `RegisterHotKey` değiştiricileri ve sanal tuş
/// kodu.
@immutable
final class Hotkey {
  const new({required this.modifiers, required this.virtualKey});

  static const alt = 0x1;
  static const ctrl = 0x2;
  static const shift = 0x4;
  static const win = 0x8;

  /// Ctrl+Shift+L.
  static const defaults = Hotkey(modifiers: ctrl | shift, virtualKey: 0x4C);

  final int modifiers;
  final int virtualKey;

  bool get _isLetter => virtualKey >= 0x41 && virtualKey <= 0x5A;
  bool get _isDigit => virtualKey >= 0x30 && virtualKey <= 0x39;
  bool get _isFunction => virtualKey >= 0x70 && virtualKey <= 0x7B;

  /// En az bir değiştirici; yalnız Shift olamaz (büyük harf yazmayı
  /// keserdi); Ctrl ile Alt birlikte olamaz (Türkçe klavyede AltGr'dir);
  /// tuş harf, rakam ya da F1-F12.
  bool get isAllowed {
    if (modifiers & ~(alt | ctrl | shift | win) != 0) return false;
    if (modifiers == 0 || modifiers == shift) return false;
    if (modifiers & ctrl != 0 && modifiers & alt != 0) return false;
    return _isLetter || _isDigit || _isFunction;
  }

  String label() => [
    if (modifiers & win != 0) 'Win',
    if (modifiers & ctrl != 0) 'Ctrl',
    if (modifiers & alt != 0) 'Alt',
    if (modifiers & shift != 0) 'Shift',
    if (_isFunction)
      'F${virtualKey - 0x6F}'
    else
      String.fromCharCode(virtualKey),
  ].join('+');

  @override
  bool operator ==(Object other) =>
      other is Hotkey &&
      other.modifiers == modifiers &&
      other.virtualKey == virtualKey;

  @override
  int get hashCode => Object.hash(modifiers, virtualKey);
}

/// Bilgisayara özgü, gizli olmayan ayarlar. Kasa kilitliyken de gerekir
/// (kısayol kasa açılmadan kaydedilir); bu yüzden kasanın dışında, düz bir
/// dosyada durur. Tasarım: `resources/docs/masaustu-doldurma.md`.
final class DesktopSettings {
  const new({
    this.hotkey = Hotkey.defaults,
    this.quickFill = true,
    this.closeToTray = true,
    this.runAtStartup = false,
    this.typingSpeed = TypingSpeed.fast,
    this.checkUpdates = true,
    this.lastUpdateCheck,
    this.skippedVersion,
    this.lock = DesktopLock.onHide,
    this.lockedSuggestions = true,
    this.extensionSeen = false,
    this.offerSave = true,
  });

  /// Bozuk ya da eksik alan varsayılanını alır; dosya gizli değildir,
  /// okunamaması yalnızca ayarın sıfırlanması demektir.
  factory fromJson(Object? json) {
    const d = DesktopSettings();
    if (json is! Map) return d;
    bool flag(String key, {required bool fallback}) =>
        json[key] is bool ? json[key] as bool : fallback;
    var hotkey = d.hotkey;
    if (json['hotkey'] case {
      'modifiers': final int modifiers,
      'key': final int key,
    }) {
      final parsed = Hotkey(modifiers: modifiers, virtualKey: key);
      if (parsed.isAllowed) hotkey = parsed;
    }
    final speed = TypingSpeed.values
        .where((s) => s.name == json['typingSpeed'])
        .firstOrNull;
    final lock = DesktopLock.values
        .where((l) => l.name == json['lock'])
        .firstOrNull;
    final checked = json['lastUpdateCheck'];
    final skipped = json['skippedVersion'];
    return DesktopSettings(
      hotkey: hotkey,
      quickFill: flag('quickFill', fallback: d.quickFill),
      closeToTray: flag('closeToTray', fallback: d.closeToTray),
      runAtStartup: flag('runAtStartup', fallback: d.runAtStartup),
      typingSpeed: speed ?? d.typingSpeed,
      checkUpdates: flag('checkUpdates', fallback: d.checkUpdates),
      lastUpdateCheck: checked is String ? DateTime.tryParse(checked) : null,
      skippedVersion: skipped is String ? skipped : null,
      lock: lock ?? d.lock,
      lockedSuggestions: flag(
        'lockedSuggestions',
        fallback: d.lockedSuggestions,
      ),
      extensionSeen: flag('extensionSeen', fallback: d.extensionSeen),
      offerSave: flag('offerSave', fallback: d.offerSave),
    );
  }

  final Hotkey hotkey;
  final bool quickFill;
  final bool closeToTray;
  final bool runAtStartup;
  final TypingSpeed typingSpeed;
  final bool checkUpdates;
  final DateTime? lastUpdateCheck;

  /// Şeridi kapatılan sürüm; daha yenisi çıkınca şerit yine görünür.
  final String? skippedVersion;

  /// Otomatik kilit. Dosya şifresiz: aynı kullanıcının bir programı süreyi
  /// uzatabilir, ama o program kasa dosyasını da okuyabilir (bilinen sınır
  /// 16); şifreleme bundan etkilenmez.
  final DesktopLock lock;

  /// Kasa kilitliyken de Zen'e önerilecek site listesi (site, ad, kullanıcı
  /// adı; parola yok) Windows'un kullanıcıya bağlı şifrelemesiyle
  /// saklanır (`LockedSiteIndex`). Kapatılınca liste silinir.
  final bool lockedSuggestions;

  /// Zen eklentisi bu bilgisayarda en az bir kez bağlandı; kilitliyken
  /// site listesi ancak ondan sonra yazılır.
  final bool extensionSeen;

  /// Zen'de gönderilen yeni şifreler için kaydetme şeridi (Faz 9).
  final bool offerSave;

  DesktopSettings copyWith({
    Hotkey? hotkey,
    bool? quickFill,
    bool? closeToTray,
    bool? runAtStartup,
    TypingSpeed? typingSpeed,
    bool? checkUpdates,
    DateTime? lastUpdateCheck,
    String? skippedVersion,
    DesktopLock? lock,
    bool? lockedSuggestions,
    bool? extensionSeen,
    bool? offerSave,
  }) => DesktopSettings(
    hotkey: hotkey ?? this.hotkey,
    quickFill: quickFill ?? this.quickFill,
    closeToTray: closeToTray ?? this.closeToTray,
    runAtStartup: runAtStartup ?? this.runAtStartup,
    typingSpeed: typingSpeed ?? this.typingSpeed,
    checkUpdates: checkUpdates ?? this.checkUpdates,
    lastUpdateCheck: lastUpdateCheck ?? this.lastUpdateCheck,
    skippedVersion: skippedVersion ?? this.skippedVersion,
    lock: lock ?? this.lock,
    lockedSuggestions: lockedSuggestions ?? this.lockedSuggestions,
    extensionSeen: extensionSeen ?? this.extensionSeen,
    offerSave: offerSave ?? this.offerSave,
  );

  Map<String, Object?> toJson() => {
    'hotkey': {'modifiers': hotkey.modifiers, 'key': hotkey.virtualKey},
    'quickFill': quickFill,
    'closeToTray': closeToTray,
    'runAtStartup': runAtStartup,
    'typingSpeed': typingSpeed.name,
    'checkUpdates': checkUpdates,
    'lastUpdateCheck': lastUpdateCheck?.toUtc().toIso8601String(),
    'skippedVersion': skippedVersion,
    'lock': lock.name,
    'lockedSuggestions': lockedSuggestions,
    'extensionSeen': extensionSeen,
    'offerSave': offerSave,
  };
}

/// `desktop_settings.json`; yazarken önce geçici dosyaya yazılır, sonra
/// adı değiştirilir.
final class DesktopSettingsStore {
  new(this._file);

  final File _file;

  Future<DesktopSettings> load() async {
    try {
      return DesktopSettings.fromJson(jsonDecode(await _file.readAsString()));
    } on FileSystemException {
      return const DesktopSettings();
    } on FormatException {
      return const DesktopSettings();
    }
  }

  Future<void> save(DesktopSettings settings) async {
    final temp = File('${_file.path}.tmp');
    await temp.writeAsString(jsonEncode(settings.toJson()), flush: true);
    await temp.rename(_file.path);
  }
}

/// `bootstrap` Windows'ta kurar; Android'de `null`.
final desktopSettingsStoreProvider = Provider<DesktopSettingsStore?>(
  (ref) => null,
);

final desktopSettingsProvider =
    AsyncNotifierProvider<DesktopSettingsController, DesktopSettings>(
      DesktopSettingsController.new,
    );

base class DesktopSettingsController extends AsyncNotifier<DesktopSettings> {
  @override
  Future<DesktopSettings> build() async =>
      await ref.watch(desktopSettingsStoreProvider)?.load() ??
      const DesktopSettings();

  /// Değişikliği uygular, kaydeder ve yeni ayarı döner.
  Future<DesktopSettings> change(
    DesktopSettings Function(DesktopSettings) update,
  ) async {
    final next = update(await future);
    state = AsyncData(next);
    await ref.read(desktopSettingsStoreProvider)?.save(next);
    return next;
  }
}
