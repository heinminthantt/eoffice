enum Env { dev, prod }

class AppConfig {
  final Env env;
  final String apiBaseUrl;
  final String appName;
  final Duration idleTimeout;
  final bool blockScreenshots;

  const AppConfig({
    required this.env,
    required this.apiBaseUrl,
    this.appName = 'SecureDoc Review',
    this.idleTimeout = const Duration(minutes: 15),
    this.blockScreenshots = true,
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
