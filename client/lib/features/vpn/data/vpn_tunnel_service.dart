import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
// PACKAGE: wireguard_flutter (^0.1.3). Every call into this plugin lives
// in this one file, behind [VpnTunnelService], so a plugin API change —
// or swapping the plugin — touches exactly one place. API surface used
// (from the package's pub.dev documentation): WireGuardFlutter.instance,
// initialize(interfaceName:), startVpn(serverAddress:, wgQuickConfig:,
// providerBundleIdentifier:), stopVpn(), stage(), vpnStageSnapshot.
// NOTE: this layer is UNVERIFIED — it has not been compiled or run on a
// device from the audit environment. First `flutter pub get` + analyze +
// a real Android device test happen on Min's machine.
import 'package:wireguard_flutter/wireguard_flutter.dart';
import 'package:wireguard_flutter/wireguard_flutter_platform_interface.dart';

enum VpnTunnelState { connected, connecting, disconnected, unavailable }

/// What the UI is allowed to know about the tunnel. Platform and plugin
/// details stop at this interface.
abstract class VpnTunnelService {
  /// True only where the plugin can actually raise a tunnel today:
  /// Android (the plugin drives VpnService and shows the system
  /// permission dialog from startVpn). iOS would need a NetworkExtension
  /// app-extension target this app does not ship yet, and desktop needs
  /// administrator/root, so both report false and the UI falls back to
  /// the setup-code (QR) flow instead of crashing.
  bool get isSupported;

  Future<void> connect(String config, {required String serverAddress});
  Future<void> disconnect();
  Future<VpnTunnelState> currentState();
  Stream<VpnTunnelState> get states;
}

class WireGuardTunnelService implements VpnTunnelService {
  static const _interfaceName = 'wg0';

  // Used by the Apple platforms only (Android ignores it); kept equal to
  // the applicationId in android/app/build.gradle.kts.
  static const _providerBundleId = 'gov.eoffice.secure_review';

  final WireGuardFlutterInterface _wg = WireGuardFlutter.instance;
  bool _initialized = false;

  @override
  bool get isSupported => !kIsWeb && Platform.isAndroid;

  VpnTunnelState _map(VpnStage stage) => switch (stage) {
        VpnStage.connected => VpnTunnelState.connected,
        VpnStage.connecting ||
        VpnStage.preparing ||
        VpnStage.authenticating ||
        VpnStage.reconnect ||
        VpnStage.waitingConnection =>
          VpnTunnelState.connecting,
        VpnStage.denied || VpnStage.noConnection => VpnTunnelState.unavailable,
        _ => VpnTunnelState.disconnected,
      };

  @override
  Stream<VpnTunnelState> get states => _wg.vpnStageSnapshot.map(_map);

  @override
  Future<VpnTunnelState> currentState() async {
    if (!isSupported) return VpnTunnelState.unavailable;
    try {
      return _map(await _wg.stage());
    } catch (_) {
      return VpnTunnelState.unavailable;
    }
  }

  @override
  Future<void> connect(String config, {required String serverAddress}) async {
    if (!isSupported) {
      throw StateError('In-app tunnel is not supported on this platform.');
    }
    if (!_initialized) {
      await _wg.initialize(interfaceName: _interfaceName);
      _initialized = true;
    }
    // On Android this is the call that makes the system show the
    // "allow VPN connection?" consent dialog the first time.
    await _wg.startVpn(
      serverAddress: serverAddress,
      wgQuickConfig: config,
      providerBundleIdentifier: _providerBundleId,
    );
  }

  @override
  Future<void> disconnect() async {
    if (!isSupported) return;
    try {
      await _wg.stopVpn();
    } catch (_) {
      // Disconnect is best-effort: logout and revoke paths call it and
      // must never fail because the tunnel was already down.
    }
  }
}
