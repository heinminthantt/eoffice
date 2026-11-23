import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../data/vpn_tunnel_service.dart';

/// One-tap VPN for the signed-in user. The whole flow is one switch:
///
/// * No device yet → the first tap creates it server-side (self-service
///   endpoint), stores the one-time config in secure storage, and raises
///   the tunnel. The user never sees a key, an IP, or a label to type.
/// * Device exists → the switch just connects/disconnects the tunnel.
/// * Admin revoked or reset the access → the status check notices (no
///   active device, or a different device id than the stored config) and
///   the dead config is forgotten; the next tap sets the device up again.
/// * Platforms where the in-app tunnel cannot run (iOS without a
///   NetworkExtension target, desktop) → the switch still does the
///   server-side setup and then shows the setup code (QR) for the
///   WireGuard app instead of pretending to connect.
class MyVpnScreen extends ConsumerStatefulWidget {
  const MyVpnScreen({super.key});

  @override
  ConsumerState<MyVpnScreen> createState() => _MyVpnScreenState();
}

class _MyVpnScreenState extends ConsumerState<MyVpnScreen> {
  Map<String, dynamic>? _status;
  String? _config; // memory only; the durable copy is in secure storage
  VpnTunnelState _tunnel = VpnTunnelState.disconnected;
  StreamSubscription<VpnTunnelState>? _tunnelSub;
  bool _loading = true, _busy = false, _wasReset = false;
  String? _error;

  bool get _hasDevice => _status?['has_active_device'] == true;
  bool get _connected =>
      _tunnel == VpnTunnelState.connected || _tunnel == VpnTunnelState.connecting;

  @override
  void initState() {
    super.initState();
    final tunnel = ref.read(vpnTunnelProvider);
    if (tunnel.isSupported) {
      _tunnelSub = tunnel.states.listen((s) {
        if (mounted) setState(() => _tunnel = s);
      });
    }
    _refresh();
  }

  @override
  void dispose() {
    _tunnelSub?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await ref.read(vpnRepoProvider).myStatus();
      final storage = ref.read(secureStorageProvider);
      final tunnel = ref.read(vpnTunnelProvider);
      var config = await storage.readVpnConfig();
      final storedId = await storage.readVpnDeviceId();
      final serverId = status['device_id']?.toString();
      var reset = false;

      if (status['has_active_device'] != true) {
        if (config != null) {
          // Revoked by an admin: the stored key is dead — forget it.
          await storage.clearVpnConfig();
          await tunnel.disconnect();
          config = null;
        }
      } else if (config != null &&
          storedId != null &&
          serverId != null &&
          storedId != serverId) {
        // Access was reset: our config belongs to a revoked device.
        await storage.clearVpnConfig();
        await tunnel.disconnect();
        config = null;
        reset = true;
      }

      var tunnelState = VpnTunnelState.disconnected;
      if (tunnel.isSupported && config != null) {
        tunnelState = await tunnel.currentState();
      }
      if (!mounted) return;
      setState(() {
        _status = status;
        _config = config;
        _tunnel = tunnelState;
        _wasReset = reset;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context)!.vpnLoadFailed);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _deviceNameHint {
    if (kIsWeb) return 'Web browser';
    if (Platform.isAndroid) return 'Android phone';
    if (Platform.isIOS) return 'iPhone';
    if (Platform.isWindows) return 'Windows computer';
    if (Platform.isMacOS) return 'Mac computer';
    if (Platform.isLinux) return 'Linux computer';
    return 'My device';
  }

  static String _endpointOf(String config) {
    final m = RegExp(r'Endpoint\s*=\s*(\S+)').firstMatch(config);
    return m?.group(1) ?? '';
  }

  Future<void> _toggle(bool on) async {
    if (!on) {
      await ref.read(vpnTunnelProvider).disconnect();
      if (mounted) setState(() => _tunnel = VpnTunnelState.disconnected);
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final storage = ref.read(secureStorageProvider);
      var config = _config ?? await storage.readVpnConfig();
      if (config == null) {
        // First tap (or first tap after a revoke/reset): set this device
        // up. replace is set when the server still shows a device whose
        // key we no longer have — the server then swaps it for this one.
        final r = await ref.read(vpnRepoProvider).createMyDevice(
              deviceName: _deviceNameHint,
              replace: _hasDevice,
            );
        config = (r['client_config'] ?? '').toString();
        if (config.isEmpty) throw Exception(l10n.vpnActionFailed);
        await storage.saveVpnConfig(config);
        if (r['id'] != null) await storage.saveVpnDeviceId(r['id'].toString());
        final status = await ref.read(vpnRepoProvider).myStatus();
        if (mounted) setState(() => _status = status);
      }
      final tunnel = ref.read(vpnTunnelProvider);
      if (tunnel.isSupported) {
        await tunnel.connect(config, serverAddress: _endpointOf(config));
        final s = await tunnel.currentState();
        if (mounted) {
          setState(() {
            _config = config;
            _tunnel = s == VpnTunnelState.unavailable ? VpnTunnelState.connecting : s;
            _wasReset = false;
          });
        }
      } else {
        // No in-app tunnel here: setup is done server-side, the setup
        // code section below is how this device gets connected.
        if (mounted) {
          setState(() {
            _config = config;
            _tunnel = VpnTunnelState.unavailable;
            _wasReset = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    final tunnelSupported = ref.read(vpnTunnelProvider).isSupported;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GovPageHeader(title: l10n.vpnMyTitle, subtitle: l10n.vpnMyHelp),
          const SizedBox(height: 14),
          if (_loading)
            const LinearProgressIndicator()
          else ...[
            GovCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _connected ? Icons.vpn_lock_rounded : Icons.vpn_key_outlined,
                        size: 28,
                        color: _connected ? t.positiveDeep : t.ink3,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _connected ? l10n.vpnConnected : l10n.vpnNotConnected,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: t.ink),
                        ),
                      ),
                      if (_busy)
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      else
                        Switch(
                          value: _connected,
                          onChanged: _toggle,
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _connected ? l10n.vpnConnectedHint : l10n.vpnConnectHint,
                    style: TextStyle(fontSize: 13, color: t.ink2),
                  ),
                  if (_wasReset) ...[
                    const SizedBox(height: 8),
                    Text(l10n.vpnWasReset, style: TextStyle(fontSize: 13, color: t.ink2)),
                  ],
                  if (!_hasDevice && _config == null) ...[
                    const SizedBox(height: 8),
                    Text(l10n.vpnFirstTime, style: TextStyle(fontSize: 13, color: t.ink2)),
                  ],
                  if (!tunnelSupported && _config != null) ...[
                    const SizedBox(height: 8),
                    Text(l10n.vpnUnavailable, style: TextStyle(fontSize: 13, color: t.ink2)),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: TextStyle(fontSize: 13, color: t.danger)),
                  ],
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _busy ? null : _refresh,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: Text(l10n.vpnRefresh),
                    ),
                  ),
                ],
              ),
            ),
            if (_config != null) ...[
              const SizedBox(height: 14),
              GovCard(
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  title: Text(l10n.vpnShowMyCode, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.ink)),
                  subtitle: Text(l10n.vpnSetupCodeHelp, style: TextStyle(fontSize: 12, color: t.ink2)),
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: QrImageView(
                        data: _config!,
                        size: 220,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(_config!, style: govMonoStyle.copyWith(fontSize: 11)),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
