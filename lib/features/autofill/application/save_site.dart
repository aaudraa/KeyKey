import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/network/asset_links_client.dart';
import 'package:keykey/features/autofill/application/app_site_check.dart';
import 'package:keykey/features/autofill/application/autofill_bridge.dart';
import 'package:keykey/features/autofill/application/autofill_matches.dart';
import 'package:keykey/features/autofill/domain/app_sites.dart';

/// Bir uygulamadan kaydedilen yeni girişe eklenecek site adresi
/// (`https://<site>`); bulunamazsa `null`. Tasarım:
/// `resources/docs/uygulama-site-eslestirme.md`, "Kaydederken uygulamanın
/// sitesi".
///
/// Önce internetsiz: Android'in uygulama için doğruladığı alan adları.
/// Yoksa ve "Siteleri internetten doğrula" açıksa uygulamanın kendi
/// sitesinin `assetlinks.json` dosyası sorulur (bildirilen alan adları ve
/// paket adından türetilen site). Web sayfası gösteren formda ve imzası
/// okunamayan uygulamada site aranmaz; ağa çıkılmaz.
final FutureProvider<String?> saveSiteProvider =
    FutureProvider.autoDispose<String?>((ref) async {
      final target = await ref.watch(autofillTargetProvider.future);
      if (target == null ||
          target.save == null ||
          target.isWeb ||
          target.showsWebPage ||
          target.certsSha256.isEmpty) {
        return null;
      }
      final bridge = ref.watch(autofillBridgeProvider);
      final domains = await appDomainsOf(bridge, target.packageName);
      final suffixes = await ref.read(publicSuffixListProvider.future);
      final derived = siteFromPackageName(target.packageName, suffixes);
      final verified = verifiedSites(domains, suffixes);
      if (verified.isNotEmpty) return _url(preferredSite(verified, derived));
      if (!await verifySitesOnlineEnabled(ref)) return null;
      final hosts = saveSiteCandidates(
        packageName: target.packageName,
        domains: domains,
        suffixes: suffixes,
      );
      if (hosts.isEmpty) return null;
      final results = await checkSitesOnline(
        packageName: target.packageName,
        certsSha256: target.certsSha256,
        hosts: hosts,
        source: ref.read(assetLinksSourceProvider),
        hasSigningCertificates: bridge.hasSigningCertificates,
      );
      final approved = {
        for (final MapEntry(key: host, value: ok) in results.entries)
          if (ok) ?suffixes.registrableDomain(host),
      };
      return _url(preferredSite(approved, derived));
    });

String? _url(String? site) => site == null ? null : 'https://$site';
