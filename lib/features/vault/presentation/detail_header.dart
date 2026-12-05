import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:keykey/app/ui/record_avatar.dart';
import 'package:keykey/features/vault/data/login_content.dart';

/// Kayıt ayrıntısının kimliği: ortada 88'lik kutucuk avatar (kartta onun
/// yerinde [face]), altında ad (28/36, en çok iki satır) ve soluk bir alt
/// satır (tasarım belgesi, "Kayıt ayrıntısı").
class DetailHeader extends StatelessWidget {
  const new({
    required this.id,
    required this.name,
    this.subtitle,
    this.face,
    this.login,
    this.icon,
    this.heroTag,
    super.key,
  });

  /// Avatarın boyu.
  static const double avatarSize = 88;

  final Uint8List id;
  final String name;
  final String? subtitle;

  /// Avatarın yerine geçen görünüm (kart yüzü).
  final Widget? face;

  /// Parola kaydı: bağlı uygulamanın simgesi avatarda görünür.
  final LoginContent? login;

  /// Baş harf yerine avatardaki simge (not).
  final IconData? icon;

  /// Listeden açılırken avatarın uçtuğu Hero.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trimmed = name.trim();
    final subtitle = this.subtitle;
    var visual =
        face ??
        RecordAvatar(
          id: id,
          login: login,
          name: name,
          icon: icon,
          size: avatarSize,
        );
    if (face == null && heroTag != null) {
      visual = Hero(tag: heroTag!, child: visual);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: visual),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            trimmed.isEmpty ? '—' : trimmed,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 28,
              height: 36 / 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// Ayrıntının alt satırındaki site: adresin alan adı, okunamazsa adresin
/// kendisi.
String siteLabel(String url) {
  final trimmed = url.trim();
  final uri = Uri.tryParse(
    trimmed.contains('://') ? trimmed : 'https://$trimmed',
  );
  final host = uri?.host ?? '';
  return host.isEmpty ? trimmed : host;
}
