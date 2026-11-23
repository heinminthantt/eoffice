import '../../../core/network/dio_client.dart';

/// Self-service VPN endpoints (Batch 6). The server decides whose device
/// it is from the session — there is deliberately no user id in any of
/// these calls, so this repository cannot act on anyone else's access.
class VpnRepository {
  final DioClient client;
  VpnRepository(this.client);

  /// {has_active_device, device_id, label, ip_address, created_at}.
  /// The status endpoint never returns key material.
  Future<Map<String, dynamic>> myStatus() async {
    final res = await client.get('/vpn/my-device/status');
    final d = res.data;
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Creates this user's own device and returns the one-time payload
  /// {id, ip_address, client_config}. The client_config contains the
  /// private key: the caller must persist it to secure storage
  /// immediately and never log or display it outside the setup-code
  /// fallback. With [replace], the server issues the new device first
  /// and revokes the user's other active devices after.
  Future<Map<String, dynamic>> createMyDevice({String? deviceName, bool replace = false}) async {
    final res = await client.post('/vpn/my-device', data: {
      if (deviceName != null && deviceName.isNotEmpty) 'device_name': deviceName,
      if (replace) 'replace': true,
    });
    final code = res.statusCode ?? 0;
    if (code != 200 && code != 201) {
      final d = res.data;
      String? msg;
      if (d is Map) {
        msg = d['message']?.toString();
        final errors = d['errors'];
        if ((msg == null || msg.isEmpty) && errors is Map && errors.isNotEmpty) {
          final first = (errors.values.first as List?)?.firstOrNull;
          msg = first?.toString();
        }
      }
      throw Exception((msg != null && msg.isNotEmpty) ? msg : 'Could not set up VPN. Please try again.');
    }
    final d = res.data;
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }
}
