import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:dio_smart_retry/dio_smart_retry.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../config/app_config.dart';
import '../security/secure_storage_service.dart';

class DioClient {
  final AppConfig config;
  final SecureStorageService storage;
  String? _inertiaVersion;
  late final Dio dio;
  /// Single jar for the lifetime of the client. It starts in-memory and
  /// upgrades its inner store to persistent once the app dir resolves.
  /// Dio snapshots interceptor *objects* when a request starts, so replacing
  /// the whole CookieManager mid-flight (as before) sent the first response's
  /// Set-Cookie into a discarded jar: every later request went out with no
  /// session/XSRF cookies -> permanent 419 -> "Invalid email or password".
  final _UpgradableJar _cookieJar = _UpgradableJar();
  bool _cookieJarReady = false;

  DioClient({required this.config, required this.storage}) {
    // Release-mode guard (assert stripped in release): fail visibly, never silently use http in prod.
    if (config.env == Env.prod && !config.apiBaseUrl.startsWith('https://')) {
      throw StateError('Prod apiBaseUrl must be https:// (got ${config.apiBaseUrl})');
    }
    dio = Dio(BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60), // large PDFs
      sendTimeout: const Duration(seconds: 30),
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'XMLHttpRequest',
      },
      // Allow redirects and client errors through so we can handle them;
      // only 5xx is treated as a Dio error.
      validateStatus: (c) => c != null && c < 500,
      // Don't follow redirects automatically — we need to handle 302s manually
      // for login and role detection.
      followRedirects: false,
      maxRedirects: 0,
    ));

    // Start with an in-memory cookie jar — PersistCookieJar without a storage
    // path defaults to '.cookies' in the current dir, which is read-only on Android.
    // _ensureCookieJarStorage() upgrades this same jar object to persistent
    // storage once path_provider resolves the app data directory, so no
    // interceptor ever needs to be replaced mid-flight.
    // (CookieManager holds its jar by reference and Dio snapshots interceptor
    // objects per request — swapping managers loses the in-flight response's
    // cookies.)

    // Cookie manager handles Set-Cookie / Cookie headers automatically
    dio.interceptors.add(CookieManager(_cookieJar));

    // Interceptor for Inertia headers and XSRF token injection
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (opts, handler) async {
        // Ensure cookie jar has persistent storage
        await _ensureCookieJarStorage();

        // Binary downloads (PDF bytes) are not Inertia pages: sending
        // X-Inertia there breaks them — a stale version answers 409 with an
        // EMPTY body, and even a correct version 302-redirects the stream
        // (Inertia treats StreamedResponse as "empty" -> Redirect::back()).
        // Either way HTML gets saved as ".pdf" -> header errors.
        // Note: dio.download forces responseType.stream, so check both.
        final isBinary = opts.responseType == ResponseType.bytes ||
            opts.responseType == ResponseType.stream;
        // Inject X-Inertia headers for Inertia-aware requests
        if (_inertiaVersion != null && !isBinary) {
          opts.headers['X-Inertia'] = 'true';
          opts.headers['X-Inertia-Version'] = _inertiaVersion;
        }

        // Inject XSRF token from cookies on state-changing requests
        final method = opts.method.toUpperCase();
        if (method == 'POST' || method == 'PUT' || method == 'PATCH' || method == 'DELETE') {
          final xsrf = await _getXsrfToken();
          if (xsrf != null) {
            opts.headers['X-XSRF-TOKEN'] = xsrf;
          }
        }

        opts.headers['X-Request-ID'] = sanitizeRequestId(
            DateTime.now().microsecondsSinceEpoch.toString());
        handler.next(opts);
      },
      onResponse: (res, handler) async {
        // validateStatus lets everything <500 through, so 401/419 arrive
        // HERE, not in onError — the onError 401 handler below is only a
        // backstop. An expired session (401) or dead CSRF/session (419)
        // means the local session is over: clear it exactly like onError.
        if (res.statusCode == 401 || res.statusCode == 419) {
          await storage.deleteToken();
          try {
            await _cookieJar.deleteAll();
          } catch (_) {}
        }
        // Handle Inertia 409 (stale asset version) with one retry
        if (res.statusCode == 409 &&
            res.requestOptions.extra['inertiaRetried'] != true) {
          await ensureInertiaVersion(force: true);
          try {
            final retry = await dio.fetch(
                res.requestOptions..extra['inertiaRetried'] = true);
            return handler.resolve(retry);
          } catch (_) {}
        }
        handler.next(res);
      },
      onError: (e, handler) async {
        if (e.response?.statusCode == 401) {
          await storage.deleteToken();
          try {
            await _cookieJar.deleteAll();
          } catch (_) {}
        }
        handler.next(e);
      },
    ));

    dio.interceptors.add(RetryInterceptor(
      dio: dio,
      logPrint: kDebugMode ? debugPrint : null,
      retries: 2,
      retryDelays: const [Duration(seconds: 1), Duration(seconds: 2)],
      retryableExtraStatuses: const {502, 503, 504},
      // Never replay non-idempotent requests: if a POST committed on the
      // server before the connection dropped (or a proxy returned 502),
      // an automatic retry creates a duplicate document / review / VPN
      // device — the server honours no idempotency key. GET/HEAD/OPTIONS
      // keep the default retry behaviour.
      retryEvaluator: (e, attempt) async {
        final method = e.requestOptions.method.toUpperCase();
        if (method != 'GET' && method != 'HEAD' && method != 'OPTIONS') {
          return false;
        }
        return defaultRetryEvaluator(e, attempt);
      },
    ));

    if (kDebugMode) {
      dio.interceptors.add(
          LogInterceptor(requestBody: false, responseBody: false));
    }
  }

  /// Upgrade the shared jar to persistent storage on the device filesystem.
  /// Runs inside onRequest before the first dispatch, so no response can
  /// ever land in the discarded in-memory store.
  Future<void> _ensureCookieJarStorage() async {
    if (_cookieJarReady) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      await _cookieJar.ensurePersistent('${dir.path}/.cookies');
      _cookieJarReady = true;
    } catch (e) {
      if (kDebugMode) debugPrint('Cookie jar storage init failed: $e');
    }
  }

  /// Ensure we hold a fresh XSRF-TOKEN cookie, seeding one when missing.
  /// Needed before login POSTs: after logout (or session expiry) the jar is
  /// empty, and POSTing bare yields 419, which the app reports as
  /// "Invalid email or password". No-op when a token is already stored.
  Future<void> ensureCsrfCookie() async {
    if (await _getXsrfToken() != null) return;
    try {
      await dio.get('/sanctum/csrf-cookie',
          options: Options(headers: {'Accept': 'application/json'}));
    } catch (_) {}
  }

  /// Extract the XSRF token from stored cookies (URL-decoded)
  Future<String?> _getXsrfToken() async {
    try {
      final uri = Uri.parse(config.apiBaseUrl);
      final cookies = await _cookieJar.loadForRequest(uri);
      for (final cookie in cookies) {
        if (cookie.name == 'XSRF-TOKEN') {
          try {
            return Uri.decodeComponent(cookie.value);
          } catch (_) {
            return cookie.value;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Clear all stored cookies (used on logout)
  Future<void> clearCookies() async {
    try {
      await _cookieJar.deleteAll();
    } catch (_) {}
  }

  static String sanitizeRequestId(String v) {
    final cleaned = v.replaceAll(RegExp(r'[^A-Za-z0-9\-_]'), '_');
    return cleaned.length > 32 ? cleaned.substring(0, 32) : cleaned;
  }

  /// Backend speaks Inertia: versioned JSON envelopes. Harvest the asset
  /// version from the login HTML once (same GET already seeds CSRF cookies).
  Future<void> ensureInertiaVersion({bool force = false}) async {
    if (_inertiaVersion != null && !force) return;
    final stashed = _inertiaVersion;
    _inertiaVersion = null; // plain HTML fetch, no X-Inertia headers
    try {
      final res = await dio.get('/login',
          options: Options(headers: {
            'Accept': 'text/html',
            // Remove Inertia headers for this request
            'X-Inertia': null,
            'X-Inertia-Version': null,
          }));
      final html = res.data is String ? res.data as String : '';
      final m = RegExp(r'data-page="([^"]*)"').firstMatch(html);
      if (m != null) {
        var page = m.group(1)!;
        for (final e in {
          '&quot;': '"',
          '&#039;': "'",
          '&amp;': '&',
          '&lt;': '<',
          '&gt;': '>'
        }.entries) {
          page = page.replaceAll(e.key, e.value);
        }
        final v = _parseInertiaVersion(page);
        if (v != null && v.isNotEmpty) _inertiaVersion = v;
      }
    } catch (_) {}
    _inertiaVersion ??= stashed;
  }

  /// Read the top-level "version" from the Inertia page payload. A plain
  /// first-match regex hits Ziggy's `"version":"id"` route binding before the
  /// real version, sticking us with "id" — after which every Inertia GET
  /// answers 409 and role detection (GET /) silently fails.
  static String? _parseInertiaVersion(String page) {
    try {
      final decoded = jsonDecode(page);
      if (decoded is Map) {
        final v = decoded['version']?.toString();
        if (v != null && v.isNotEmpty) return v;
      }
    } catch (_) {}
    return RegExp(r'"version"\s*:\s*"([^"]+)"').firstMatch(page)?.group(1);
  }

  /// Unwrap an Inertia envelope to its props; pass through plain maps.
  static Map<String, dynamic> props(Response res) {
    final d = res.data;
    if (d is Map) {
      if (d['props'] is Map) {
        return Map<String, dynamic>.from(d['props'] as Map);
      }
      return Map<String, dynamic>.from(d);
    }
    return <String, dynamic>{};
  }

  /// GET request — follows redirects manually to capture Inertia props
  Future<Response> get(String path,
      {Map<String, dynamic>? query, Options? options}) async {
    var res = await dio.get(path, queryParameters: query, options: options);

    // Follow redirects manually (up to 5 hops) to reach the final Inertia page
    int hops = 0;
    while (_isRedirect(res.statusCode) && hops < 5) {
      final location = res.headers['location']?.firstOrNull;
      if (location == null) break;
      final redirectPath = _toRelativePath(location);
      res = await dio.get(redirectPath,
          options: options?.copyWith(
                followRedirects: false,
                maxRedirects: 0,
              ) ??
              Options(followRedirects: false, maxRedirects: 0));
      hops++;
    }
    return res;
  }

  /// POST request
  Future<Response> post(String path, {dynamic data, Options? options}) =>
      dio.post(path, data: data, options: options);

  /// Binary download (PDF bytes) shared by every viewer/download entry point.
  /// Follows redirects manually like [get] (base options disable auto-follow),
  /// so a 302 (session/login redirect) can never be mistaken for PDF bytes —
  /// callers still validate the %PDF- header and report status on mismatch.
  Future<Uint8List> getBytes(String path, {Map<String, dynamic>? query}) async {
    var res = await dio.get<List<int>>(
      path,
      queryParameters: query,
      options: Options(responseType: ResponseType.bytes, followRedirects: false, maxRedirects: 0),
    );
    int hops = 0;
    while (_isRedirect(res.statusCode) && hops < 5) {
      final location = res.headers['location']?.firstOrNull;
      if (location == null) break;
      res = await dio.get<List<int>>(
        _toRelativePath(location),
        options: Options(responseType: ResponseType.bytes, followRedirects: false, maxRedirects: 0),
      );
      hops++;
    }
    final data = res.data;
    if (data == null || data.isEmpty) {
      throw Exception(
        'Empty response (HTTP ${res.statusCode ?? '?'})'
        '${res.headers.value('location') != null ? ' -> ${res.headers.value('location')}' : ''}',
      );
    }
    return Uint8List.fromList(data);
  }

  bool _isRedirect(int? code) =>
      code == 301 || code == 302 || code == 303 || code == 307 || code == 308;

  /// Convert an absolute URL or relative path to a path relative to baseUrl
  String _toRelativePath(String location) {
    try {
      final uri = Uri.parse(location);
      if (uri.hasScheme) {
        // Absolute URL — extract path + query
        return uri.path + (uri.query.isNotEmpty ? '?${uri.query}' : '');
      }
    } catch (_) {}
    return location;
  }
}

/// CookieJar that starts in-memory and upgrades to file-backed storage once
/// the app directory is known. The object identity never changes, so the
/// single CookieManager keeps working across the upgrade with zero loss:
/// every request awaits the upgrade in onRequest before dispatch.
class _UpgradableJar implements CookieJar {
  CookieJar _inner = DefaultCookieJar();
  bool _upgraded = false;

  @override
  bool get ignoreExpires => _inner.ignoreExpires;

  Future<void> ensurePersistent(String path) async {
    if (_upgraded) return;
    final cookieDir = Directory(path);
    if (!cookieDir.existsSync()) cookieDir.createSync(recursive: true);
    _inner = PersistCookieJar(
      ignoreExpires: true,
      storage: FileStorage(path),
    );
    _upgraded = true;
  }

  @override
  Future<List<Cookie>> loadForRequest(Uri uri) => _inner.loadForRequest(uri);

  @override
  Future<void> saveFromResponse(Uri uri, List<Cookie> cookies) =>
      _inner.saveFromResponse(uri, cookies);

  @override
  Future<void> deleteAll() => _inner.deleteAll();

  @override
  Future<void> delete(Uri uri, [bool withDomainSharedCookie = false]) =>
      _inner.delete(uri, withDomainSharedCookie);
}
