import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:keykey/app/app.dart';
import 'package:keykey/app/bootstrap.dart';
import 'package:keykey/app/licenses.dart';
import 'package:keykey/features/autofill/application/autofill_bridge.dart';
import 'package:keykey/features/autofill/presentation/autofill_app.dart';
import 'package:keykey/features/lock/application/unlock_prompt.dart';
import 'package:keykey/features/passkey/application/passkey_bridge.dart';
import 'package:keykey/features/passkey/presentation/passkey_app.dart';

/// Windows'ta [args] C++'tan gelir: Windows açılırken `--background`.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  registerDataLicenses();
  final overrides = await bootstrap();
  runApp(
    ProviderScope(
      overrides: [
        ...overrides,
        startedInBackgroundProvider.overrideWithValue(
          args.contains('--background'),
        ),
      ],
      child: const KeyKeyApp(),
    ),
  );
}

/// Otomatik doldurma ekranının giriş noktası. Android'deki `AutofillActivity`
/// bunu ayrı bir Flutter motorunda çalıştırır; kasayı kendisi açar.
@pragma('vm:entry-point')
Future<void> autofillMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final overrides = await bootstrap();
  runApp(
    ProviderScope(
      overrides: [
        ...overrides,
        autofillBridgeProvider.overrideWithValue(PigeonAutofillBridge()),
      ],
      child: const AutofillApp(),
    ),
  );
}

/// Passkey penceresinin giriş noktası. Android'deki `PasskeyActivity` bunu
/// ayrı bir Flutter motorunda çalıştırır; kasayı kendisi açar.
@pragma('vm:entry-point')
Future<void> passkeyMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final overrides = await bootstrap();
  runApp(
    ProviderScope(
      overrides: [
        ...overrides,
        passkeyBridgeProvider.overrideWithValue(PigeonPasskeyBridge()),
      ],
      child: const PasskeyApp(),
    ),
  );
}
