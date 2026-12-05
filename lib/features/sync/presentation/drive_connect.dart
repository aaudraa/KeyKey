import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/core/network/sync_transport.dart';
import 'package:keykey/core/platform/drive_auth.dart';
import 'package:keykey/features/lock/application/external_activity_gate.dart';
import 'package:keykey/features/settings/data/app_settings.dart';

/// Google hesabını seçtirir ve Drive izni alır. Yalnızca kullanıcının
/// dokunduğu bir düğmeden çağrılır: hesap seçici ve Google'ın izin ekranı
/// açılır. İkisi de ayrı etkinlik olduğundan [ExternalActivityGate] içinde
/// yürür; Android'de kasa en fazla 3 dakika kilitlenmeden bekler (Windows'ta
/// erteleme gerekmez).
///
/// Vazgeçilirse `null`. Google Play hizmetleri yoksa ya da izin alınamazsa
/// [SyncTransportException] (`googleUnavailable`, `unauthorized`).
Future<DriveSyncSettings?> connectDrive(WidgetRef ref) async {
  final auth = ref.read(driveAuthProvider);
  final gate = ref.read(externalActivityGateProvider.notifier);
  final chosen = await gate.run(auth.chooseAccount);
  if (chosen == null) return null;
  // Sonraki eşitlemeler ayardaki küçük harfli adla izin ister; Android'de
  // hesap eşitliği harf duyarlı olduğundan ilk izin de aynı adla istenir.
  final settings = DriveSyncSettings(account: chosen);
  final result = await gate.run(
    () => auth.authorize(settings.account, interactive: true),
  );
  return _granted(result) ? settings : null;
}

/// İzin alındıysa `true`, vazgeçildiyse `false`; öteki sonuçlar
/// [SyncTransportException].
bool _granted(DriveAuthorization result) => switch (result) {
  DriveAuthorized() => true,
  DriveAuthCancelled() => false,
  DriveAuthUnavailable() => throw const SyncTransportException(
    SyncFailureKind.googleUnavailable,
  ),
  DriveConsentRequired() || DriveAuthFailed() =>
    throw const SyncTransportException(SyncFailureKind.unauthorized),
};

/// Senkronun bağlı olduğu hesap için izni yeniden ister (izin ekranı
/// açılabilir). İzin alınırsa `true`, vazgeçilirse `false`; çağıran izin
/// alınınca eşitler. İzin alınamazsa [SyncTransportException], tıpkı
/// [connectDrive] gibi.
Future<bool> reconnectDrive(WidgetRef ref, String account) async {
  final auth = ref.read(driveAuthProvider);
  final result = await ref
      .read(externalActivityGateProvider.notifier)
      .run(() => auth.authorize(account, interactive: true));
  return _granted(result);
}
