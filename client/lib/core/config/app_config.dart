enum Env { dev, prod }

class AppConfig {
  final Env env;
  final String apiBaseUrl;
  final String appName;
  final Duration idleTimeout;
  final bool blockScreenshots;

  /// SPKI SHA-256 certificate pins (base64) for the API host, enforced by
  /// DioClient only when non-empty (see dio_client.dart, S-9). Empty, the
  /// default everywhere, means platform TLS validation exactly as before.
  ///
  /// To obtain the pin for the production server (run on any machine with
  /// openssl, against the live host):
  ///   openssl s_client -connect HOST:443 -servername HOST </dev/null 2>/dev/null \
  ///     | openssl x509 -pubkey -noout \
  ///     | openssl pkey -pubin -outform der \
  ///     | openssl dgst -sha256 -binary | base64
  /// Then set the result here for the prod config (ideally via a
  /// --dart-define the const constructor reads, like API_URL) and ship a
  /// build. Include the NEXT certificate's pin before rotating, or the app
  /// will reject the rotated certificate.
  final List<String> certificatePins;

  const AppConfig({
    required this.env,
    required this.apiBaseUrl,
    this.appName = 'SecureDoc Review',
    this.idleTimeout = const Duration(minutes: 15),
    this.blockScreenshots = true,
    this.certificatePins = const [],
  });

  static const dev = AppConfig(
    env: Env.dev,
    // ponytail: emulator-only default; physical device needs LAN IP via --dart-define=API_URL=http://<host-lan-ip>:8000
    apiBaseUrl: String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:8000'),
  );

  static const prod = AppConfig(
    env: Env.prod,
    // Set via --dart-define=API_URL=https://docs.example.gov . Fail visibly, never silently point at dev.
    apiBaseUrl: String.fromEnvironment('API_URL', defaultValue: 'https://docs.example.gov'),
  );

  bool get isSecure => apiBaseUrl.startsWith('https://');
}
