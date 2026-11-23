import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/security/secure_storage_service.dart';
import '../../vpn/data/vpn_tunnel_service.dart';

class AuthRepository {
  final DioClient client;
  final SecureStorageService storage;

  /// Optional so tests and non-VPN builds can construct without a tunnel;
  /// the app's provider always passes one (see providers.dart).
  final VpnTunnelService? tunnel;
  AuthRepository(this.client, this.storage, {this.tunnel});

  /// Pending 2FA challenge token (set when login answers
  /// two_factor_required). Opaque and short-lived: the backend binds the
  /// SMS challenge to this token, never to a client-supplied user id.
  String? pendingTwoFactorChallengeToken;

  /// 'ok' | 'two_factor' (check [pendingTwoFactorChallengeToken]) — throws on failure.
  Future<String> login({
    required String email,
    required String password,
  }) async {
    await client.ensureInertiaVersion();
    // After logout the cookie jar is empty; seed a fresh CSRF cookie or
    // this POST 419s and looks like "invalid email or password".
    await client.ensureCsrfCookie();

    final res = await client.dio.post(
      '/login',
      data: {
        'email': email,
        'password': password,
      },
      options: Options(
        followRedirects: false,
        maxRedirects: 0,
      ),
    );

    // 2FA step-up: password right, SMS code required (JSON either way).
    final twoFactor = res.data is Map && res.data['two_factor_required'] == true;
    if (twoFactor) {
      final token = res.data['challenge_token'];
      if (token is String && token.isNotEmpty) {
        pendingTwoFactorChallengeToken = token;
        return 'two_factor';
      }
      // An older backend still answers with a raw user_id. There is no safe
      // way to complete the challenge against it (the verify endpoint now
      // requires the bound challenge token), so fail readably instead of
      // crashing or sending a user_id the server will not accept.
      throw Exception(
          'Two-factor sign-in needs a server update. Please contact your administrator.');
    }

    // Laravel/Inertia successful login: 302 redirect away from /login
    if ((res.statusCode == 302 || res.statusCode == 303) &&
        !(res.headers['location']?.firstOrNull?.contains('/login') ?? false)) {
      // Session auth is cookie-based — we just mark that we're logged in
      await storage.saveToken(SecureStorageService.sessionActiveToken);
      await _storeRole();
      return 'ok';
    }

    // API token login (if backend returns JSON with token)
    final token = res.data is Map ? res.data['token'] as String? : null;
    if (token != null) {
      await storage.saveToken(token);
      await _storeRole();
      return 'ok';
    }

    // Successful 200 login (some Inertia configs)
    if (res.statusCode == 200) {
      // Check if it's a redirect-like Inertia response or plain success
      await storage.saveToken(SecureStorageService.sessionActiveToken);
      await _storeRole();
      return 'ok';
    }

    throw Exception('Invalid email or password');
  }

  /// Complete the SMS challenge. Backend answers JSON ({ok:true} or 422
  /// {message}) since the client always sends Accept: application/json.
  Future<bool> verifyTwoFactor({required String challengeToken, required String code}) async {
    final res = await client.dio.post('/2fa/verify', data: {
      'challenge_token': challengeToken,
      'code': code,
    });
    if (res.statusCode == 200 && res.data is Map && res.data['ok'] == true) {
      pendingTwoFactorChallengeToken = null;
      await storage.saveToken(SecureStorageService.sessionActiveToken);
      await _storeRole();
      return true;
    }
    return false;
  }

  Future<String> forgotPassword(String email) async {
    final res = await client.dio.post('/forgot-password', data: {'email': email});
    if (res.data is Map && res.data['message'] is String) {
      return res.data['message'] as String;
    }
    return 'If the email exists, a reset code was sent.';
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      await client.dio.post('/reset-password', data: {
        'email': email,
        'code': code,
        'password': password,
        'password_confirmation': passwordConfirmation,
      });
    } on DioException catch (e) {
      final msg = e.response?.data is Map ? e.response?.data['message']?.toString() : null;
      throw Exception(msg ?? 'Reset failed');
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      await client.post('/password/change', data: {
        'current_password': currentPassword,
        'password': password,
        'password_confirmation': passwordConfirmation,
      });
    } on DioException catch (e) {
      throw Exception(_validationMessage(e, 'Password change failed'));
    }
  }

  /// Step 1: send enrolment code to a new phone number.
  Future<void> enableTwoFactor(String phone) async {
    try {
      await client.post('/2fa/enable', data: {'phone': phone});
    } on DioException catch (e) {
      throw Exception(_validationMessage(e, 'Could not send code'));
    }
  }

  Future<void> confirmTwoFactor(String code) async {
    try {
      await client.post('/2fa/confirm', data: {'code': code});
      await _storeRole(); // refresh two_factor_enabled/phone snapshot
    } on DioException catch (e) {
      throw Exception(_validationMessage(e, 'Invalid or expired code'));
    }
  }

  Future<void> disableTwoFactor(String password) async {
    try {
      await client.post('/2fa/disable', data: {'password': password});
      await _storeRole();
    } on DioException catch (e) {
      throw Exception(_validationMessage(e, 'Could not disable 2FA'));
    }
  }

  /// Snapshot the profile the backend shares on every Inertia page.
  Future<void> _persistUser(Map<String, dynamic> user) async {
    final role = user['role']?.toString();
    final name = user['name']?.toString();
    final email = user['email']?.toString();
    final phone = user['phone']?.toString();

    if (role != null && role.isNotEmpty) await storage.saveRole(role);
    if (name != null && name.isNotEmpty) await storage.saveUserName(name);
    if (email != null && email.isNotEmpty) await storage.saveUserEmail(email);
    if (phone != null && phone.isNotEmpty) await storage.saveUserPhone(phone);
    await storage.saveTwoFactor(user['two_factor_enabled'] == true);

    final dept = user['department'];
    if (dept is Map) {
      final label = [
        dept['name']?.toString() ?? '',
        dept['code']?.toString() ?? '',
      ].where((e) => e.isNotEmpty).join(' ');
      if (label.isNotEmpty) await storage.saveUserDept(label);
    }
  }

  static String _validationMessage(DioException e, String fallback) {
    final d = e.response?.data;
    if (d is Map) {
      final errors = d['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = (errors.values.first as List?)?.firstOrNull;
        if (first != null) return first.toString();
      }
      final msg = d['message'];
      if (msg is String && msg.isNotEmpty) return msg;
    }
    return fallback;
  }

  /// Fetch the authenticated user's role and profile from the backend.
  ///
  /// The tricky part: `GET /` redirects admins to `/admin/inbox` (302).
  /// We follow the redirect manually and extract the Inertia props
  /// from whichever endpoint serves the final page.
  Future<void> _storeRole() async {
    try {
      // Use the DioClient.get() which follows redirects automatically.
      // For admins: GET / → 302 → /admin/inbox → 200 with Inertia props
      // For uploaders: GET / → 200 with Inertia props (Dashboard)
      final res = await client.get('/');

      final props = DioClient.props(res);

      final auth = props['auth'];
      final user = auth?['user'] as Map<String, dynamic>?;

      if (user != null) {
        await _persistUser(user);
        return;
      }

      // Fallback: If the response didn't have auth.user in props,
      // try the /admin/inbox endpoint directly (for admin users)
      await _tryExtractRoleFromEndpoint('/admin/inbox');
    } catch (e) {
      debugPrint('Failed to store user information: $e');
      // Don't rethrow — a failed role fetch shouldn't block the login.
      // The app will default to 'uploader' role which is a safe fallback.
    }
  }

  /// Try to extract user role from a specific endpoint's Inertia props
  Future<bool> _tryExtractRoleFromEndpoint(String endpoint) async {
    try {
      final res = await client.get(endpoint);
      final props = DioClient.props(res);
      final auth = props['auth'];
      final user = auth?['user'] as Map<String, dynamic>?;

      if (user != null) {
        await _persistUser(user);
        return true;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Role probe failed for $endpoint: $e');
    }
    return false;
  }

  Future<void> logout() async {
    // A logged-out device must not stay on the office network: stop the
    // VPN tunnel and forget this device's config (which holds a private
    // key) before the session ends. clearAll() below would wipe the
    // config anyway; the explicit clear keeps that guarantee even if
    // clearAll's scope ever changes.
    try {
      await tunnel?.disconnect();
    } catch (_) {}
    try {
      await storage.clearVpnConfig();
    } catch (_) {}
    try {
      await client.post('/logout');
    } catch (e) {
      // Logout must finish locally even when the server call fails.
      if (kDebugMode) debugPrint('Logout request failed: $e');
    }
    await client.clearCookies();
    await storage.clearAll();
  }
}
