import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';
import 'dart:io';
import 'core/config/app_config.dart';
import 'core/di/providers.dart';
import 'core/security/jailbreak_service.dart';
import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows) {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(const WindowOptions(
      size: Size(1360, 860),
      minimumSize: Size(1024, 680),
      center: true,
      title: 'Secure Document Review',
      titleBarStyle: TitleBarStyle.normal,
    ), () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  // Test hook: --dart-define=SCREENSHOT_OK=true disables FLAG_SECURE so
  // automated screenshot tests can see the UI. Default stays protected.
  const screenshotOk = bool.fromEnvironment('SCREENSHOT_OK', defaultValue: false);
  await SecurityHardening.enableScreenshotProtection(!screenshotOk);

  const envStr = String.fromEnvironment('ENV', defaultValue: 'dev');
  final config = envStr == 'prod' ? AppConfig.prod : AppConfig.dev;
  // Release-mode guard: assert() is stripped in release, so enforce https:// loudly.
  if (envStr == 'prod' && !config.isSecure) {
    throw StateError('Prod API_URL must be https:// (got ${config.apiBaseUrl}). Rebuild with --dart-define=API_URL=https://...');
  }

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
      ],
      child: SecureDocApp(config: config),
    ),
  );
}
