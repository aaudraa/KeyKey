import 'dart:async';
import 'dart:typed_data';

import 'package:keykey/core/backup/backup_codec.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/core/vault/vault_session.dart';
import 'package:keykey/features/settings/data/app_settings.dart';
import 'package:keykey/features/sync/application/sync_join.dart';
import 'package:keykey/features/sync/application/sync_merger.dart';
import 'package:keykey/features/sync/application/sync_service.dart';

/// Ağa çıkmayan eşitleme: çağrıları sayar, istenirse kapıda bekler.
final class FakeSyncService implements SyncService {
  int calls = 0;
  final caches = <SyncCache?>[];
  Completer<void>? gate;
  Exception? error;
  List<SyncIssue> issues = const [];
  bool changedLocal = false;
  DateTime at = DateTime.utc(2026, 11, 20, 12);
  List<SyncDevice> devices = const [SyncDevice(device: 'a1b2c3', self: true)];

  /// Klasör denetiminin sonucu ya da hatası.
  FolderState folder = const FolderEmpty();
  Exception? inspectError;
  final inspected = <SyncSettings>[];

  /// Denetlemede verilen kasa kimlikleri; yeni telefonda `null`.
  final inspectedVaults = <Uint8List?>[];

  /// Kaldırılan telefonlar; [removeError] verilirse kaldırma hata verir.
  final removed = <String>[];
  Exception? removeError;

  /// Biten eşitlemeler ve kaldırmalar, sırasıyla ("sync", "remove").
  final events = <String>[];

  static final String digest = 'ab' * 32;

  @override
  Future<SyncResult> sync(
    VaultSession session,
    SyncSettings settings, {
    SyncCache? cache,
  }) async {
    calls++;
    caches.add(cache);
    await gate?.future;
    events.add('sync');
    final failure = error;
    if (failure != null) throw failure;
    return SyncResult(
      at: at,
      digest: digest,
      issues: issues,
      changedLocal: changedLocal,
      uploaded: true,
      devices: devices,
    );
  }

  @override
  Future<FolderState> inspect(SyncSettings settings, Uint8List? vaultId) async {
    inspected.add(settings);
    inspectedVaults.add(vaultId);
    final failure = inspectError;
    if (failure != null) throw failure;
    return folder;
  }

  @override
  Future<void> removeDevice(SyncSettings settings, String device) async {
    final failure = removeError;
    if (failure != null) throw failure;
    events.add('remove');
    removed.add(device);
  }
}

/// Sahte katılma: verilenleri tutar, [next] ile yeni oturum döner.
final class FakeSyncJoin implements SyncJoin {
  VaultSession Function()? next;
  Exception? error;

  /// Katılırken kasaya yazılıyormuş gibi çağrılır.
  void Function()? onJoin;
  int joins = 0;
  String? secret;
  bool? isRecoveryKey;
  SyncSettings? settings;

  @override
  Future<VaultSession> join({
    required VaultSession current,
    required BackupFile remote,
    required String secret,
    required bool isRecoveryKey,
    required SyncSettings settings,
  }) async {
    this.secret = secret;
    this.isRecoveryKey = isRecoveryKey;
    this.settings = settings;
    final failure = error;
    if (failure != null) throw failure;
    joins++;
    onJoin?.call();
    return next!();
  }
}

/// Kotlin köprüsünün yerine Google yetkilendirmesi. Varsayılan: Play
/// hizmetleri var, hesap seçici `furkan@gmail.com` döner, izin verilir.
final class FakeDriveAuth implements DriveAuth {
  bool available = true;
  String? account = 'furkan@gmail.com';

  /// Verilirse hesap seçici bu tamamlanana kadar açık kalır.
  Completer<String?>? pendingChoice;

  /// Sırayla dönülecek sonuçlar; boşsa izin verilir.
  final results = <DriveAuthorization>[];

  /// `authorize` çağrılarındaki `interactive` değerleri.
  final interactive = <bool>[];

  /// `authorize` çağrılarındaki hesaplar.
  final authorized = <String>[];
  int choices = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<String?> chooseAccount() async {
    choices++;
    final pending = pendingChoice;
    if (pending != null) return await pending.future;
    return account;
  }

  @override
  Future<DriveAuthorization> authorize(
    String account, {
    required bool interactive,
  }) async {
    this.interactive.add(interactive);
    authorized.add(account);
    return results.isEmpty
        ? const DriveAuthorized('ya29.deneme')
        : results.removeAt(0);
  }

  @override
  Future<void> clearToken(String token) async {}

  /// `forget` çağrılarındaki hesaplar.
  final forgotten = <String>[];

  @override
  Future<void> forget(String account) async => forgotten.add(account);
}
