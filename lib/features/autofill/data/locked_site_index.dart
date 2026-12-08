import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/platform/platform_api.g.dart';
import 'package:keykey/features/vault/data/login_content.dart';
import 'package:keykey/features/vault/data/login_repository.dart';

/// Kilitliyken Zen'e önerilecek site listesinin dosyası; yalnızca Windows'ta
/// `bootstrap` verir.
final lockedSiteIndexFileProvider = Provider<File?>((ref) => null);

/// Kasa kilitliyken de Zen'in listesinde hangi sitede hangi kayıt olduğunu
/// göstermek için kayıtların **site, ad ve kullanıcı adı** (parola, not,
/// 2FA yok) ayrı bir dosyada, Windows'un kullanıcıya bağlı şifrelemesiyle
/// (DPAPI) durur. Bu Windows kullanıcısının programları dosyayı sormadan
/// açabilir; disk çalınırsa Windows parolası olmadan açılamaz. Parolalar
/// kasada kalır: listeden seçilen kayıt Hello ya da ana parolayla kasa
/// açıldıktan sonra doldurulur. Tasarım: `resources/docs/guvenlik-tasarimi.md`,
/// "Kilitliyken öneriler"; proje sahibinin kararı (2026-12-08).
final class LockedSiteIndex {
  const new(this.file, this.api);

  final File file;
  final DesktopApi api;

  static const _version = 1;

  /// Kasanın web kayıtlarını yazar (çöptekiler ve adresi olmayanlar
  /// girmez). Şifreleme başarısızsa eski dosya silinir: eskimiş bir liste
  /// silinen bir kaydı göstermesin.
  Future<void> write(Uint8List vaultId, Iterable<LoginItem> items) async {
    final entries = [
      for (final item in items)
        if (!item.content.isTrashed && item.content.urls.isNotEmpty)
          {
            'id': base64.encode(item.id),
            'name': item.content.name,
            'username': item.content.username,
            'urls': item.content.urls,
          },
    ];
    final plain = utf8.encode(
      jsonEncode({
        'v': _version,
        'vault': base64.encode(vaultId),
        'items': entries,
      }),
    );
    final Uint8List? sealed;
    try {
      sealed = await api.protectForUser(plain);
    } on Exception {
      await delete();
      return;
    }
    if (sealed == null) {
      await delete();
      return;
    }
    final temp = File('${file.path}.tmp');
    try {
      await temp.writeAsBytes(sealed, flush: true);
      await temp.rename(file.path);
    } on FileSystemException {
      // Yazılamadıysa eski liste kalmasın: silinmiş bir kaydı göstermesin.
      await delete();
    }
  }

  /// [vaultId] kasasının listesi; dosya yoksa, açılamıyorsa ya da başka
  /// bir kasanınsa `null`. Kayıtların yalnızca ad, kullanıcı adı ve
  /// adresleri dolu (parola boş).
  Future<List<LoginItem>?> read(Uint8List vaultId) async {
    final Uint8List sealed;
    try {
      if (!file.existsSync()) return null;
      sealed = await file.readAsBytes();
    } on FileSystemException {
      return null;
    }
    final Uint8List? plain;
    try {
      plain = await api.unprotectForUser(sealed);
    } on Exception {
      return null;
    }
    if (plain == null) return null;
    try {
      final json = jsonDecode(utf8.decode(plain));
      if (json is! Map<String, Object?> ||
          json['v'] != _version ||
          json['vault'] is! String ||
          !listEquals(base64.decode(json['vault']! as String), vaultId)) {
        return null;
      }
      final items = json['items'];
      if (items is! List) return null;
      return [
        for (final entry in items)
          if (entry case {
            'id': final String id,
            'name': final String name,
            'username': final String username,
            'urls': final List<Object?> urls,
          })
            LoginItem(
              id: base64.decode(id),
              content: LoginContent(
                name: name,
                username: username,
                urls: urls.whereType<String>().toList(),
              ),
              createdAt: DateTime.fromMillisecondsSinceEpoch(0),
              updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
            ),
      ];
    } on FormatException {
      return null;
    }
  }

  Future<void> delete() async {
    for (final f in [file, File('${file.path}.tmp')]) {
      try {
        if (f.existsSync()) await f.delete();
      } on FileSystemException {
        // Silinemezse bir sonraki yazma üstüne yazar.
      }
    }
  }
}
