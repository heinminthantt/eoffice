import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

enum DeviceFormFactor { phone, tablet, desktop }

class PlatformInfo {
  static bool get isWindows => !kIsWeb && Platform.isWindows;
  static bool get isIOS => !kIsWeb && Platform.isIOS;

  static DeviceFormFactor formFactor(BuildContext c) {
    final w = MediaQuery.sizeOf(c).width;
    if (isWindows || w >= 900) return DeviceFormFactor.desktop;
    if (w >= 600) return DeviceFormFactor.tablet;
    return DeviceFormFactor.phone;
  }

  static bool isTablet(BuildContext c) => formFactor(c) == DeviceFormFactor.tablet;
  static bool isDesktop(BuildContext c) => formFactor(c) == DeviceFormFactor.desktop;

  // ponytail: kept ≤2.0 — higher base scales rastered 48MB+ pages that
  // janked scrolling on all devices for no visible gain at typical sizes.
  static double pdfScaleFor(BuildContext c) {
    if (isWindows) return 2.0;
    if (isIOS && isTablet(c)) return 2.0;
    if (isTablet(c)) return 1.8;
    return 1.6;
  }
}
