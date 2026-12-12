import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/desktop_bridge.dart';
import 'package:keykey/core/platform/platform_api.g.dart';

/// "Bu sitede sorma" listesinin dosyası; yalnızca Windows'ta `bootstrap`
/// verir.
final neverSaveSitesFileProvider = Provider<File?>((ref) => null);

/// Liste; dosya ya da Windows köprüsü yoksa `null`.
final neverSaveSitesProvider = Provider<NeverSaveSites?>((ref) {
  final file = ref.watch(neverSaveSitesFileProvider);
  final api = ref.watch(desktopBridgeProvider)?.api;
  return file == null || api == null ? null : NeverSaveSites(file, api);
});

/// Zen'de kaydetme şeridinin sorulmayacağı siteler (kayıtlı alan adı).
/// Kasa kilitliyken de okunabilmesi için kasada değil, ayrı bir dosyada,
/// Windows'un kullanıcıya bağlı şifrelemesiyle (DPAPI) durur: bu Windows
/// kullanıcısının programları açabilir, disk çalınırsa açılamaz
/// (`LockedSiteIndex` ile aynı sınır). Tasarım:
/// `resources/docs/sifre-kaydetme.md`, "KeyKey (Dart)".
final class NeverSaveSites {
  const new(this.file, this.api);

  final File file;
  final DesktopApi api;

  static const _version = 1;

  /// Listedeki siteler; dosya yoksa ya da açılamıyorsa boş küme.
  Future<Set<String>> read() async {
    final Uint8List sealed;
    try {
      sealed = await file.readAsBytes();
    } on FileSystemException {
      return {};
    }
    try {
      final plain = await api.unprotectForUser(sealed);
      if (plain == null) return {};
      final json = jsonDecode(utf8.decode(plain));
      if (json case {'v': _version, 'sites': final List<Object?> sites}) {
        return {...sites.whereType<String>()};
      }
    } on Object {
      // Bozuk ya da başka bir kullanıcının dosyası: liste boş sayılır.
    }
    return {};
  }

  Future<void> add(String site) async {
    await _write({...await read(), site});
  }

  Future<void> remove(String site) async {
    final sites = await read();
    if (sites.remove(site)) await _write(sites);
  }

  /// Şifrelenemezse dosyaya dokunulmaz: eski liste kalır.
  Future<void> _write(Set<String> sites) async {
    final plain = utf8.encode(
      jsonEncode({'v': _version, 'sites': sites.toList()..sort()}),
    );
    final Uint8List? sealed;
    try {
      sealed = await api.protectForUser(plain);
    } on Exception {
      return;
    }
    if (sealed == null) return;
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(sealed, flush: true);
    await temp.rename(file.path);
  }
}
