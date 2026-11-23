import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/security/jailbreak_service.dart';

class SecureScreenWrapper extends StatefulWidget {
  final Widget child;
  final VoidCallback onIdleTimeout;
  final AppConfig config;
  const SecureScreenWrapper({super.key, required this.child, required this.onIdleTimeout, required this.config});

  @override
  State<SecureScreenWrapper> createState() => _SecureScreenWrapperState();
}

class _SecureScreenWrapperState extends State<SecureScreenWrapper> {
  Timer? _idleTimer;
  DateTime? _lastReset;

  void _resetTimer({bool force = false}) {
    // ponytail: onPointerMove fires dozens of times/sec during scroll/draw —
    // rebuilding the Timer each event churned the event queue app-wide.
    // Down is exact; moves only extend the deadline at most every 30s.
    if (!force &&
        _lastReset != null &&
        DateTime.now().difference(_lastReset!) < const Duration(seconds: 30)) {
      return;
    }
    _lastReset = DateTime.now();
    _idleTimer?.cancel();
    _idleTimer = Timer(widget.config.idleTimeout, widget.onIdleTimeout);
  }

  @override
  void initState() {
    super.initState();
    _resetTimer(force: true);
    // Test hook mirrors main.dart: --dart-define=SCREENSHOT_OK=true leaves
    // FLAG_SECURE off so automated screenshot tests can see the UI.
    const screenshotOk = bool.fromEnvironment('SCREENSHOT_OK', defaultValue: false);
    if (widget.config.blockScreenshots && !screenshotOk) {
      SecurityHardening.enableScreenshotProtection(true);
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _resetTimer(force: true),
      onPointerMove: (_) => _resetTimer(),
      child: widget.child,
    );
  }
}
