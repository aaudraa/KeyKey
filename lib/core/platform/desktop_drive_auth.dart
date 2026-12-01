import 'dart:convert';
import 'dart:typed_data';

import 'package:keykey/core/crypto/device_secret_cipher.dart';
import 'package:keykey/core/network/drive_client.dart';
import 'package:keykey/core/network/google_desktop_auth.dart';
import 'package:keykey/core/network/sync_transport.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/core/storage/vault_store.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:sodium/sodium_sumo.dart';

/// Masaüstünde (Windows) Google Drive izni: tarayıcıda bir kez giriş,
/// yenileme jetonu bu cihazda kasa anahtarıyla şifreli (`device_secrets`),
/// sonraki eşitlemeler tarayıcısız. Tasarım: resources/docs/windows.md,
/// "Google Drive (masaüstü)".
///
/// Erişim jetonu yalnızca bellekte. Saklanan jeton hesabıyla birlikte
/// şifrelenir; başka bir hesap için kullanılmaz.
///
/// "Senkrondan kur"da henüz kasa yoktur: izin bellekte tutulur, klasör ve
/// senkron dosyası onunla okunur; kasa kurulup açılınca ilk izin isteğinde
/// (ilk eşitleme) şifrelenip saklanır.
final class DesktopDriveAuth implements DriveAuth {
  new({
    required this._store,
    required this._sodium,
    required this._session,
    required this._google,
    Future<String> Function(String accessToken)? accountEmail,
  }) : _accountEmail = accountEmail ?? DriveClient.accountEmail;

  static const String _name = VaultStore.driveRefreshToken;

  final VaultStore _store;
  final SodiumSumo _sodium;
  final VaultSession? Function() _session;
  final DesktopGoogleAuth? _google;
  final Future<String> Function(String accessToken) _accountEmail;

  /// [chooseAccount]'ta alınan, "Bağlan" onaylanınca saklanacak izin.
  ({String account, DesktopGrant grant})? _pending;

  /// Kasası olmayan bilgisayarda ("Senkrondan kur") alınan, kasa açılınca
  /// saklanacak izin.
  ({String account, DesktopGrant grant})? _unsaved;

  /// [_pending] kasa yokken mi alındı.
  bool _pendingWithoutVault = false;

  /// Bellekteki erişim jetonu.
  ({String account, String token, DateTime expiresAt})? _access;

  /// Son saklanan izin ve hangi oturumun anahtarıyla saklandığı. Başka
  /// kasaya katılma ya da geri yükleme cihaz sırlarını siler ve anahtarı
  /// değiştirir; izin yeni oturumda yeniden saklanır, yoksa erişim jetonu
  /// bitince tarayıcıda yeniden giriş gerekirdi.
  ({String account, String refreshToken})? _saved;
  VaultSession? _savedFor;

  @override
  Future<bool> isAvailable() async => _google != null;

  @override
  Future<String?> chooseAccount() async {
    final google = _google;
    if (google == null) return null;
    _pending = null;
    _unsaved = null;
    // Kasa yoksa kurulum ekranındayız ("Senkrondan kur").
    final withoutVault = _session() == null;
    final grant = await _signIn(google);
    if (grant == null) return null;
    // Tarayıcıda geçen sürede kasa kilitlendiyse izin bellekte bekletilmez.
    if (!withoutVault && !_open()) return null;
    final account = await _accountOf(grant.accessToken);
    _pending = (account: account, grant: grant);
    _pendingWithoutVault = withoutVault;
    return account;
  }

  @override
  Future<DriveAuthorization> authorize(
    String account, {
    required bool interactive,
  }) async {
    final google = _google;
    if (google == null) return const DriveAuthUnavailable();
    final wanted = account.trim().toLowerCase();
    final session = _session();
    if (session == null || session.isDisposed) {
      return _authorizeWithoutVault(wanted);
    }

    final unsaved = _unsaved;
    if (unsaved != null) {
      _unsaved = null;
      if (unsaved.account == wanted) {
        await _save(session, wanted, unsaved.grant.refreshToken);
      }
    }

    final pending = _pending;
    if (pending != null && pending.account == wanted) {
      _pending = null;
      return await _keep(session, wanted, pending.grant);
    }

    final saved = _saved;
    if (saved != null &&
        saved.account == wanted &&
        !identical(_savedFor, session)) {
      if (await _read(session) == null) {
        await _save(session, wanted, saved.refreshToken);
      }
      _savedFor = session;
    }

    final access = _access;
    if (access != null &&
        access.account == wanted &&
        DateTime.now().isBefore(access.expiresAt)) {
      return DriveAuthorized(access.token);
    }
    _access = null;

    final stored = await _read(session);
    if (stored != null && stored.account == wanted) {
      try {
        final token = await google.refresh(stored.refreshToken);
        _access = (
          account: wanted,
          token: token.accessToken,
          expiresAt: token.expiresAt,
        );
        return DriveAuthorized(token.accessToken);
      } on DesktopAuthRevoked {
        _saved = null;
        await _store.deleteDeviceSecret(_name);
      } on DesktopAuthFailed {
        return const DriveAuthFailed();
      }
    }

    if (!interactive) return const DriveConsentRequired();
    final grant = await _signIn(google, loginHint: wanted);
    if (grant == null) return const DriveAuthCancelled();
    // Tarayıcıda geçen sürede kasa kilitlendiyse oturumun anahtarı gitti;
    // izin saklanamaz.
    if (session.isDisposed) return const DriveAuthFailed();
    if (await _accountOf(grant.accessToken) != wanted) {
      return const DriveAuthFailed();
    }
    return await _keep(session, wanted, grant);
  }

  @override
  Future<void> clearToken(String token) async {
    if (_access?.token == token) _access = null;
  }

  @override
  Future<void> forget(String account) async {
    _pending = null;
    _unsaved = null;
    _access = null;
    _saved = null;
    _savedFor = null;
    _google?.cancel();
    await _store.deleteDeviceSecret(_name);
  }

  Future<DesktopGrant?> _signIn(
    DesktopGoogleAuth google, {
    String? loginHint,
  }) async {
    try {
      return await google.signIn(loginHint: loginHint);
    } on DesktopAuthFailed {
      throw const SyncTransportException(SyncFailureKind.unauthorized);
    } on DesktopAuthRevoked {
      // Süresi geçmiş ya da kullanılmış kod (`invalid_grant`).
      throw const SyncTransportException(SyncFailureKind.unauthorized);
    }
  }

  /// Kasa yokken yalnızca "Senkrondan kur"da alınan izin geçer; yoksa
  /// (kasa kilitli) izin verilmez.
  DriveAuthorization _authorizeWithoutVault(String wanted) {
    final pending = _pending;
    _pending = null;
    if (pending != null && _pendingWithoutVault && pending.account == wanted) {
      _unsaved = pending;
      _access = (
        account: wanted,
        token: pending.grant.accessToken,
        expiresAt: pending.grant.expiresAt,
      );
    }
    final access = _access;
    if (_unsaved?.account == wanted &&
        access != null &&
        access.account == wanted &&
        DateTime.now().isBefore(access.expiresAt)) {
      return DriveAuthorized(access.token);
    }
    return const DriveAuthFailed();
  }

  bool _open() {
    final session = _session();
    return session != null && !session.isDisposed;
  }

  Future<String> _accountOf(String accessToken) async =>
      (await _accountEmail(accessToken)).trim().toLowerCase();

  Future<DriveAuthorization> _keep(
    VaultSession session,
    String account,
    DesktopGrant grant,
  ) async {
    if (session.isDisposed) return const DriveAuthFailed();
    await _save(session, account, grant.refreshToken);
    _access = (
      account: account,
      token: grant.accessToken,
      expiresAt: grant.expiresAt,
    );
    return DriveAuthorized(grant.accessToken);
  }

  Future<void> _save(
    VaultSession session,
    String account,
    String refreshToken,
  ) async {
    final plain = Uint8List.fromList(
      utf8.encode(
        jsonEncode({'account': account, 'refreshToken': refreshToken}),
      ),
    );
    final cipher = DeviceSecretCipher(
      _sodium,
      session.vaultKey,
      session.header.vaultId,
    );
    try {
      await _store.writeDeviceSecret(_name, cipher.encrypt(_name, plain));
      _saved = (account: account, refreshToken: refreshToken);
      _savedFor = session;
    } finally {
      cipher.dispose();
      plain.fillRange(0, plain.length, 0);
    }
  }

  Future<({String account, String refreshToken})?> _read(
    VaultSession session,
  ) async {
    final blob = await _store.readDeviceSecret(_name);
    if (blob == null) return null;
    final cipher = DeviceSecretCipher(
      _sodium,
      session.vaultKey,
      session.header.vaultId,
    );
    final Uint8List? plain;
    try {
      plain = cipher.decrypt(_name, blob);
    } finally {
      cipher.dispose();
    }
    if (plain == null) return null;
    try {
      return switch (jsonDecode(utf8.decode(plain))) {
        {'account': final String account, 'refreshToken': final String token}
            when token.isNotEmpty =>
          (account: account, refreshToken: token),
        _ => null,
      };
    } on FormatException {
      return null;
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }
}
