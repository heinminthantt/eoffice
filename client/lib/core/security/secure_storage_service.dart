import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Never throws: when the OS keychain is unreachable (e.g. Linux snap
/// sandbox blocking the Secret portal), every op falls back to an
/// in-memory store so login and the app keep working. The real session
/// credential is the HttpOnly cookie jar (already persistent), so only
/// cached profile bits are lost on restart in degraded mode.
class SecureStorageService {
  static const _tokenKey = 'auth_token';
  static const _roleKey = 'user_role';
  /// Sentinel for cookie-based (Inertia) sessions — the real credential is the
  /// HttpOnly session cookie, this flag only records "logged in".
  static const sessionActiveToken = 'session_active';

  final FlutterSecureStorage _store;
  final Map<String, String> _mem = {};
  bool _degradedLogged = false;

  SecureStorageService({FlutterSecureStorage? store})
      : _store = store ??
            const FlutterSecureStorage(
              // v11 defaults are encrypted (AES-GCM + RSA OAEP) — no flags needed.
              aOptions: AndroidOptions(),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device, synchronizable: false),
              wOptions: WindowsOptions(useBackwardCompatibility: false),
            );

  void _degraded(Object e) {
    _mem['__degraded__'] = '1';
    if (!_degradedLogged) {
      _degradedLogged = true;
      debugPrint('SecureStorage degraded to memory fallback: $e');
    }
  }

  Future<void> _write(String key, String? value) async {
    try {
      if (value == null) {
        await _store.delete(key: key);
      } else {
        await _store.write(key: key, value: value);
      }
      _mem.remove(key);
    } catch (e) {
      _degraded(e);
      if (value == null) {
        _mem.remove(key);
      } else {
        _mem[key] = value;
      }
    }
  }

  Future<String?> _read(String key) async {
    try {
      return await _store.read(key: key) ?? _mem[key];
    } catch (e) {
      _degraded(e);
      return _mem[key];
    }
  }

  Future<void> saveToken(String token) => _write(_tokenKey, token);
  Future<String?> readToken() => _read(_tokenKey);
  Future<void> deleteToken() => _write(_tokenKey, null);
  Future<bool> isLoggedIn() async => await readToken() != null;

  Future<void> saveRole(String v) => _write(_roleKey, v);
  Future<String?> readRole() => _read(_roleKey);

  static const _nameKey = 'user_name';
  Future<void> saveUserName(String v) => _write(_nameKey, v);
  Future<String?> readUserName() => _read(_nameKey);

  static const _emailKey = 'user_email';
  Future<void> saveUserEmail(String v) => _write(_emailKey, v);
  Future<String?> readUserEmail() => _read(_emailKey);

  static const _phoneKey = 'user_phone';
  Future<void> saveUserPhone(String v) => _write(_phoneKey, v);
  Future<String?> readUserPhone() => _read(_phoneKey);

  static const _2faKey = 'user_2fa';
  Future<void> saveTwoFactor(bool v) => _write(_2faKey, v ? '1' : '0');
  Future<bool> readTwoFactor() async => await _read(_2faKey) == '1';

  static const _localeKey = 'app_locale';
  Future<void> saveLocale(String v) => _write(_localeKey, v);
  Future<String?> readLocale() => _read(_localeKey);

  static const _themeKey = 'app_theme';
  Future<void> saveTheme(String v) => _write(_themeKey, v);
  Future<String?> readTheme() => _read(_themeKey);

  static const _deptKey = 'user_department_label';
  Future<void> saveUserDept(String v) => _write(_deptKey, v);
  Future<String?> readUserDept() => _read(_deptKey);

  /// Generic small-string preferences (viewer tool settings, per-document
  /// reading positions). Not secrets, but this store is the app's existing
  /// persistence path and keeps the degraded-mode fallback behaviour.
  static const _prefPrefix = 'pref:';
  Future<void> savePref(String key, String value) => _write('$_prefPrefix$key', value);
  Future<String?> readPref(String key) => _read('$_prefPrefix$key');

  /// Generic namespaced entries for subsystems that manage their own keys
  /// (currently only the cookie jar's secure storage adapter in DioClient).
  /// Same never-throws / degraded-to-memory semantics as the typed entries.
  Future<String?> readEntry(String key) => _read(key);
  Future<void> writeEntry(String key, String value) => _write(key, value);
  Future<void> deleteEntry(String key) => _write(key, null);


  // ── VPN (one-click, Batch 6) ───────────────────────────────────────
  // This device's own WireGuard client config. It contains a private
  // key, so it lives ONLY here (OS keychain) — never in plain files,
  // never logged. Cleared on logout (clearAll below, plus an explicit
  // clear in AuthRepository.logout) and whenever the server says the
  // device was revoked or reset.
  static const _vpnConfigKey = 'vpn_client_config';
  static const _vpnDeviceIdKey = 'vpn_device_id';
  Future<void> saveVpnConfig(String v) => _write(_vpnConfigKey, v);
  Future<String?> readVpnConfig() => _read(_vpnConfigKey);
  Future<void> saveVpnDeviceId(String v) => _write(_vpnDeviceIdKey, v);
  Future<String?> readVpnDeviceId() => _read(_vpnDeviceIdKey);
  Future<void> clearVpnConfig() async {
    await _write(_vpnConfigKey, null);
    await _write(_vpnDeviceIdKey, null);
  }
  Future<void> clearAll() async {
    _mem.clear();
    try {
      await _store.deleteAll();
    } catch (e) {
      _degraded(e);
    }
  }
}
