import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/network/sync_transport.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/features/lock/application/external_activity_gate.dart';
import 'package:keykey/features/settings/data/app_settings.dart';

/// Google hesabını seçtirir ve Drive izni alır. Yalnızca kullanıcının
/// dokunduğu bir düğmeden çağrılır: hesap seçici ve Google'ın izin ekranı
/// açılır. İkisi de ayrı etkinlik olduğundan [ExternalActivityGate] içinde
/// yürür; kasa en fazla 3 dakika kilitlenmeden bekler.
///
/// Vazgeçilirse `null`. Google Play hizmetleri yoksa ya da izin alınamazsa
/// [SyncTransportException] (`googleUnavailable`, `unauthorized`).
Future<DriveSyncSettings?> connectDrive(WidgetRef ref) async {
  final auth = ref.read(driveAuthProvider);
  final gate = ref.read(externalActivityGateProvider.notifier);
  final account = await gate.run(auth.chooseAccount);
  if (account == null) return null;
  final result = await gate.run(
    () => auth.authorize(account, interactive: true),
  );
  return switch (result) {
    DriveAuthorized() => DriveSyncSettings(account: account),
    DriveAuthCancelled() => null,
    DriveAuthUnavailable() => throw const SyncTransportException(
      SyncFailureKind.googleUnavailable,
    ),
    DriveConsentRequired() || DriveAuthFailed() =>
      throw const SyncTransportException(SyncFailureKind.unauthorized),
  };
}

/// Senkronun bağlı olduğu hesap için izni yeniden ister (izin ekranı
/// açılabilir). İzin alınırsa `true`; çağıran ardından eşitler.
Future<bool> reconnectDrive(WidgetRef ref, String account) async {
  final auth = ref.read(driveAuthProvider);
  final result = await ref
      .read(externalActivityGateProvider.notifier)
      .run(() => auth.authorize(account, interactive: true));
  return result is DriveAuthorized;
}
