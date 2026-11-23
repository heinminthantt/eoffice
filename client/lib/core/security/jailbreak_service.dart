import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:screen_protector/screen_protector.dart';

class SecurityHardening {
  static Future<bool> isCompromised() async {
    if (kDebugMode) return false;
    if (Platform.isAndroid) {
      for (final p in [
        '/system/xbin/su',
        '/system/bin/su',
        '/sbin/su',
        '/system/app/Superuser.apk',
        '/data/local/su',
        '/data/local/xbin/su',
      ]) {
        try {
          if (await File(p).exists()) return true;
        } catch (e) {
          if (kDebugMode) debugPrint('Root probe failed for $p: $e');
        }
      }
    }
    if (Platform.isIOS) {
      for (final p in [
        '/Applications/Cydia.app',
        '/private/var/lib/apt',
        '/private/var/stash',
      ]) {
        try {
          if (await File(p).exists()) return true;
        } catch (e) {
          if (kDebugMode) debugPrint('Root probe failed for $p: $e');
        }
      }
    }
    return false;
  }

  static Future<void> enableScreenshotProtection(bool enable) async {
    try {
      if (enable) {
        await ScreenProtector.preventScreenshotOn();
        await ScreenProtector.protectDataLeakageOn();
      } else {
        await ScreenProtector.preventScreenshotOff();
        await ScreenProtector.protectDataLeakageOff();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Screenshot protection toggle failed: $e');
    }
  }
}
