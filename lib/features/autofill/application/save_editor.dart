import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/features/vault/data/login_content.dart';

/// Zen'in kaydetme şeridinden düzenlemeye geçen kayıt: yeni kayıtta
/// yalnızca taslak, güncellemede kaydın kimliği de.
final class SaveEditRequest {
  const new(this.draft, {this.existingId});

  final LoginContent draft;
  final Uint8List? existingId;
}

final saveEditorProvider = NotifierProvider<SaveEditor, SaveEditRequest?>(
  SaveEditor.new,
);

/// Şeritteki "Düzenle" (ya da Hello'suz kaydetme): KeyKey'in penceresi
/// kayıt ekranında, taslakla açılır. Tasarım: `resources/docs/
/// sifre-kaydetme.md`, "Kullanıcının gördüğü" 4. madde.
final class SaveEditor extends Notifier<SaveEditRequest?> {
  @override
  SaveEditRequest? build() => null;

  // Ayarlayıcı değil: istek bir olay, okunması `take` ile.
  // ignore: use_setters_to_change_properties
  void request(SaveEditRequest request) => state = request;

  /// Kayıt ekranı taslağı alınca istek düşer.
  SaveEditRequest? take() {
    final current = state;
    state = null;
    return current;
  }
}
