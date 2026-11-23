import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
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

    // S-9: SPKI certificate pinning, enforced ONLY when pins are configured
    // in AppConfig (empty by default). With no pins configured the adapter
    // is never touched and platform TLS validation behaves exactly as
    // before. dart:io consults badCertificateCallback for certificates the
    // platform does not itself trust (self-signed / private CA, the
    // self-hosted deployment case): the connection is then accepted only
    // when the leaf certificate's SPKI SHA-256 matches a configured pin.
    final pins = config.certificatePins;
    if (pins.isNotEmpty) {
      dio.httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () {
          final client = HttpClient();
          client.badCertificateCallback =
              (cert, host, port) => _spkiPinMatches(cert, pins);
          return client;
        },
      );
    }

    // Start with an in-memory cookie jar. _ensureCookieJarStorage()
    // upgrades this same jar object to persistent secure storage, so no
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
          } catch (e) {
            if (kDebugMode) debugPrint('Inertia 409 retry failed: $e');
          }
        }
        handler.next(res);
      },
      onError: (e, handler) async {
        if (e.response?.statusCode == 401) {
          await storage.deleteToken();
          try {
            await _cookieJar.deleteAll();
          } catch (err) {
            if (kDebugMode) debugPrint('Cookie jar clear on 401 failed: $err');
          }
        }
        handler.next(e);
      },
    ));

    dio.interceptors.add(RetryInterceptor(
      dio: dio,
      logPrint: kDebugMode ? debugPrint : null,
      retries: 2,
      retryDelays: const [Duration(seconds: 1), Duration(seconds: 2)],
      // Never replay non-idempotent requests: if a POST committed on the
      // server before the connection dropped (or a proxy returned 502),
      // an automatic retry creates a duplicate document / review / VPN
      // device — the server honours no idempotency key. GET/HEAD/OPTIONS
      // keep the default retry behaviour.
      // (In dio_smart_retry 7.x the default evaluator is the static
      // RetryInterceptor.defaultRetryEvaluator; 502/503/504 are already
      // in its defaultRetryableStatuses, and the package forbids passing
      // retryableExtraStatuses together with a custom evaluator.)
      retryEvaluator: (e, attempt) async {
        final method = e.requestOptions.method.toUpperCase();
        if (method != 'GET' && method != 'HEAD' && method != 'OPTIONS') {
          return false;
        }
        return RetryInterceptor.defaultRetryEvaluator(e, attempt);
      },
    ));

    if (kDebugMode) {
      dio.interceptors.add(
          LogInterceptor(requestBody: false, responseBody: false));
    }
  }

  /// Upgrade the shared jar to persistent storage. Runs inside onRequest
  /// before the first dispatch, so no response can ever land in the
  /// discarded in-memory store.
  ///
  /// Batch 8 (S-6): persistence is now flutter_secure_storage (OS keystore)
  /// via [_SecureCookieStorage], not plaintext files. The documents
  /// directory is only resolved to clean up the legacy plaintext
  /// `.cookies` directory written by older builds.
  Future<void> _ensureCookieJarStorage() async {
    if (_cookieJarReady) return;
    try {
      String? legacyPath;
      try {
        final dir = await getApplicationDocumentsDirectory();
        legacyPath = '${dir.path}/.cookies';
      } catch (e) {
        if (kDebugMode) debugPrint('Cookie legacy path lookup failed: $e');
      }
      await _cookieJar.ensurePersistent(
        storage: _SecureCookieStorage(storage),
        legacyPath: legacyPath,
      );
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
    } catch (e) {
      if (kDebugMode) debugPrint('CSRF cookie seed failed: $e');
    }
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
    } catch (e) {
      if (kDebugMode) debugPrint('XSRF token read failed: $e');
    }
    return null;
  }

  /// Clear all stored cookies (used on logout)
  Future<void> clearCookies() async {
    try {
      await _cookieJar.deleteAll();
    } catch (e) {
      if (kDebugMode) debugPrint('Cookie jar clear failed: $e');
    }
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
    } catch (e) {
      if (kDebugMode) debugPrint('Inertia version harvest failed: $e');
    }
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
    } catch (e) {
      if (kDebugMode) debugPrint('Inertia version JSON parse failed: $e');
    }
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
    } catch (e) {
      if (kDebugMode) debugPrint('Redirect location parse failed: $e');
    }
    return location;
  }

  /// True when the leaf certificate's SubjectPublicKeyInfo SHA-256 (base64)
  /// is one of [pins]. Fails closed on an unparsable certificate.
  static bool _spkiPinMatches(X509Certificate cert, List<String> pins) {
    final spki = _spkiDer(cert.der);
    if (spki == null) return false;
    final digest = base64Encode(sha256.convert(spki).bytes);
    return pins.contains(digest);
  }

  /// (headerBytes, contentBytes) of the DER TLV starting at [off].
  static (int, int) _derTlv(Uint8List b, int off) {
    var i = off + 1; // tag byte (the fields walked here use single-byte tags)
    final first = b[i++];
    var len = 0;
    if (first & 0x80 == 0) {
      len = first;
    } else {
      final n = first & 0x7F;
      for (var k = 0; k < n; k++) {
        len = (len << 8) | b[i++];
      }
    }
    return (i - off, len);
  }

  /// The DER bytes of the SubjectPublicKeyInfo inside a DER certificate:
  /// Certificate SEQ -> TBSCertificate SEQ -> optional [0] version, then
  /// serial, signature, issuer, validity, subject -> SPKI SEQ.
  static Uint8List? _spkiDer(Uint8List certDer) {
    try {
      var (h, _) = _derTlv(certDer, 0);
      var off = h;
      (h, _) = _derTlv(certDer, off); // TBSCertificate SEQUENCE
      off += h;
      if (certDer[off] == 0xA0) {
        final (hh, ll) = _derTlv(certDer, off); // [0] version
        off += hh + ll;
      }
      for (var i = 0; i < 5; i++) {
        final (hh, ll) = _derTlv(certDer, off);
        off += hh + ll;
      }
      final (hh, ll) = _derTlv(certDer, off); // SubjectPublicKeyInfo
      return Uint8List.sublistView(certDer, off, off + hh + ll);
    } catch (_) {
      return null;
    }
  }
}

/// CookieJar that starts in-memory and upgrades to persistent storage once
/// the app is ready. The object identity never changes, so the single
/// CookieManager keeps working across the upgrade with zero loss:
/// every request awaits the upgrade in onRequest before dispatch.
class _UpgradableJar implements CookieJar {
  CookieJar _inner = DefaultCookieJar();
  bool _upgraded = false;

  @override
  bool get ignoreExpires => _inner.ignoreExpires;

  Future<void> ensurePersistent({
    required Storage storage,
    String? legacyPath,
  }) async {
    if (_upgraded) return;
    _inner = PersistCookieJar(
      // Batch 8 (S-6): honour cookie expiry (was ignoreExpires: true, which
      // kept expired session cookies alive indefinitely) and persist via
      // the supplied secure storage instead of plaintext files.
      ignoreExpires: false,
      storage: storage,
    );
    _upgraded = true;
    // Best-effort removal of the legacy plaintext `.cookies` directory
    // written by older builds. The storage move signs users out once;
    // nothing else reads that directory.
    if (legacyPath != null) {
      try {
        final legacy = Directory(legacyPath);
        if (await legacy.exists()) await legacy.delete(recursive: true);
      } catch (e) {
        if (kDebugMode) debugPrint('Legacy cookie dir cleanup failed: $e');
      }
    }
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

/// cookie_jar [Storage] backed by flutter_secure_storage (through
/// [SecureStorageService]) so session cookies, the real credential, are
/// encrypted at rest by the OS keystore instead of plaintext files (S-6).
/// Keys are prefixed so they cannot collide with the app's own entries;
/// SecureStorageService.clearAll() on logout wipes them with everything
/// else. In SecureStorageService's degraded mode (keychain unreachable)
/// entries fall back to memory, so login keeps working but cookies do not
/// survive a restart — the same trade-off the service already documents.
/// Flagged: needs compile/run verification with the pinned cookie_jar.
class _SecureCookieStorage implements Storage {
  final SecureStorageService _secure;
  _SecureCookieStorage(this._secure);

  static String _k(String key) => 'cookiejar:$key';

  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {}

  @override
  Future<String?> read(String key) => _secure.readEntry(_k(key));

  @override
  Future<void> write(String key, String value) =>
      _secure.writeEntry(_k(key), value);

  @override
  Future<void> delete(String key) => _secure.deleteEntry(_k(key));

  @override
  Future<void> deleteAll(List<String> keys) async {
    for (final key in keys) {
      await _secure.deleteEntry(_k(key));
    }
  }
}
