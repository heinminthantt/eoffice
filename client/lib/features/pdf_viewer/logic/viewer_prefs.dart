import 'dart:convert';
import '../../../core/security/secure_storage_service.dart';

/// Local persistence for the PDF viewer (Xodo-style spec §5.2 and §5.6):
/// the reviewer's last-used tool settings are global, while the reading
/// position is remembered per document. Annotation *content* is never
/// stored here — it stays per-document on the server.
class ViewerPrefs {
  final SecureStorageService _store;
  const ViewerPrefs(this._store);

  static const _toolSettingsKey = 'viewer_tool_settings';
  static String _positionKey(String publicId) => 'viewer_position_$publicId';

  Future<void> saveToolSettings(Map<String, dynamic> settings) async {
    try {
      await _store.savePref(_toolSettingsKey, jsonEncode(settings));
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> readToolSettings() async {
    try {
      final raw = await _store.readPref(_toolSettingsKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> savePosition(String publicId, {required int page, required double zoom}) async {
    try {
      await _store.savePref(_positionKey(publicId), jsonEncode({'page': page, 'zoom': zoom}));
    } catch (_) {}
  }

  Future<({int page, double zoom})?> readPosition(String publicId) async {
    try {
      final raw = await _store.readPref(_positionKey(publicId));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final page = decoded['page'];
      final zoom = decoded['zoom'];
      return (
        page: page is num ? page.toInt() : 1,
        zoom: zoom is num ? zoom.toDouble() : 1.0,
      );
    } catch (_) {
      return null;
    }
  }
}
