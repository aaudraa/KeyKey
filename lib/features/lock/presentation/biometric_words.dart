import 'package:keykey/l10n/generated/app_localizations.dart';

/// Biyometrik açmanın metinleri: Android'de parmak izi, Windows'ta Windows
/// Hello (resources/docs/windows.md, "Windows Hello").
final class BiometricWords {
  factory(AppLocalizations l10n, {required bool hello}) => hello
      ? BiometricWords._(
          setting: l10n.settingsBiometricHello,
          settingHint: l10n.settingsBiometricHelloHint,
          notEnrolled: l10n.settingsBiometricHelloNotEnrolled,
          useButton: l10n.lockUseBiometricHello,
          invalidated: l10n.biometricInvalidatedHello,
          failed: l10n.biometricFailedHello,
          enableFailed: l10n.biometricEnableFailedHello,
          reenable: l10n.biometricReenableHello,
        )
      : BiometricWords._(
          setting: l10n.settingsBiometric,
          settingHint: l10n.settingsBiometricHint,
          notEnrolled: l10n.settingsBiometricNotEnrolled,
          useButton: l10n.lockUseBiometric,
          invalidated: l10n.biometricInvalidated,
          failed: l10n.biometricFailed,
          enableFailed: l10n.biometricEnableFailed,
          reenable: l10n.biometricReenable,
        );

  const new _({
    required this.setting,
    required this.settingHint,
    required this.notEnrolled,
    required this.useButton,
    required this.invalidated,
    required this.failed,
    required this.enableFailed,
    required this.reenable,
  });

  final String setting;
  final String settingHint;
  final String notEnrolled;
  final String useButton;
  final String invalidated;
  final String failed;
  final String enableFailed;

  /// Biyometrik açma kapandığında iletinin sonuna eklenir.
  final String reenable;
}
