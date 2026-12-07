import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:keykey/features/autofill/domain/domain_name.dart';
import 'package:keykey/features/autofill/domain/login_matcher.dart';
import 'package:keykey/features/autofill/domain/public_suffix_list.dart';
import 'package:keykey/features/autofill/domain/quick_fill_target.dart';
import 'package:keykey/features/vault/application/login_search.dart';
import 'package:keykey/features/vault/data/login_repository.dart';

/// Kısayolla doldurmada seçim penceresinin iki listesi.
final class RankedLogins {
  const new({required this.suggested, required this.others});

  /// Tahminle öne alınanlar. Hiçbiri kendiliğinden doldurulmaz.
  final List<LoginItem> suggested;

  /// Geri kalanlar, ada göre.
  final List<LoginItem> others;
}

final _separator = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Karşılaştırılacak sözcükler: Türkçe harfler sadeleşir, 3 harften kısa
/// sözcükler atılır ("de", "ac" gibi ekler ve kısaltmalar her şeyle eşleşir).
Set<String> _words(String text) => {
  for (final word in foldForSearch(text).split(_separator))
    if (word.length >= 3) word,
};

/// Kayıtları hedefe göre sıralar. Tasarım: `resources/docs/
/// masaustu-doldurma.md`, "Öneri (tahmin)". Bu yalnızca bir tahmindir:
/// pencere başlığını program ya da site belirler. [suffixes] henüz
/// yüklenmediyse alan adının tamamının ilk etiketi kullanılır. Eklentinin
/// bildirdiği çerçevede tahmin yoktur: adres eşleşmesi kullanılır.
RankedLogins rankLogins({
  required QuickFillTarget target,
  required Iterable<LoginItem> items,
  required PublicSuffixList? suffixes,
  Uint8List? lastChoiceId,
}) {
  final targetWords = _words(target.siteTitle);
  if (!target.isBrowser) {
    final exe = target.exeName;
    targetWords.addAll(
      _words(exe.endsWith('.exe') ? exe.substring(0, exe.length - 4) : exe),
    );
  }

  // Zen eklentisiyle site kesin bilinir: yalnızca adresi eşleşenler
  // (Android'deki kural), ada bakılmaz.
  final host = target.frame?.origin.host;

  bool matches(LoginItem item) {
    if (host != null) {
      if (suffixes != null) return webMatchKind(item, host, suffixes) != null;
      return item.content.urls.any((u) => DomainName.hostOfUrl(u) == host);
    }
    if (_words(item.content.name).any(targetWords.contains)) return true;
    for (final url in item.content.urls) {
      final host = DomainName.hostOfUrl(url);
      if (host == null) continue;
      final site = suffixes?.registrableDomain(host) ?? host;
      if (targetWords.contains(foldForSearch(site.split('.').first))) {
        return true;
      }
    }
    return false;
  }

  int byName(LoginItem a, LoginItem b) =>
      foldForSearch(a.content.name).compareTo(foldForSearch(b.content.name));

  LoginItem? last;
  final matched = <LoginItem>[];
  final others = <LoginItem>[];
  for (final item in items) {
    if (item.content.isTrashed) continue;
    if (lastChoiceId != null && listEquals(item.id, lastChoiceId)) {
      last = item;
    } else if (matches(item)) {
      matched.add(item);
    } else {
      others.add(item);
    }
  }
  matched.sort(byName);
  others.sort(byName);
  return RankedLogins(suggested: [?last, ...matched], others: others);
}
