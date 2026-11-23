import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../network/dio_client.dart';
import '../security/secure_storage_service.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/documents/data/document_repository.dart';
import '../../features/admin/data/admin_repository.dart';
import '../../features/vpn/data/vpn_repository.dart';
import '../../features/vpn/data/vpn_tunnel_service.dart';

/// Central configuration provider — can be overridden in ProviderScope for staging/prod
final appConfigProvider = Provider<AppConfig>((ref) => AppConfig.dev);

final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

/// Shared Dio client provider with interceptors, timeouts, and auth
final dioClientProvider = Provider<DioClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final storage = ref.watch(secureStorageProvider);
  return DioClient(config: config, storage: storage);
});

/// In-app WireGuard tunnel (Batch 6). All plugin calls live behind this
/// abstraction; on platforms without tunnel support it reports
/// isSupported == false and the VPN screen falls back to the setup code.
final vpnTunnelProvider = Provider<VpnTunnelService>((ref) {
  return WireGuardTunnelService();
});

final vpnRepoProvider = Provider<VpnRepository>((ref) {
  final dio = ref.watch(dioClientProvider);
  return VpnRepository(dio);
});

final authRepoProvider = Provider<AuthRepository>((ref) {
  final dio = ref.watch(dioClientProvider);
  final storage = ref.watch(secureStorageProvider);
  return AuthRepository(dio, storage, tunnel: ref.watch(vpnTunnelProvider));
});

final docRepoProvider = Provider<DocumentRepository>((ref) {
  final dio = ref.watch(dioClientProvider);
  return DocumentRepository(dio);
});

final adminRepoProvider = Provider<AdminRepository>((ref) {
  final dio = ref.watch(dioClientProvider);
  return AdminRepository(dio);
});

final roleProvider = FutureProvider<String?>((ref) {
  return ref.watch(secureStorageProvider).readRole();
});

final userNameProvider = FutureProvider<String?>((ref) {
  return ref.watch(secureStorageProvider).readUserName();
});

final userDeptProvider = FutureProvider<String?>((ref) {
  return ref.watch(secureStorageProvider).readUserDept();
});

final userPhoneProvider = FutureProvider<String?>((ref) {
  return ref.watch(secureStorageProvider).readUserPhone();
});

final twoFactorProvider = FutureProvider<bool>((ref) {
  return ref.watch(secureStorageProvider).readTwoFactor();
});

/// App language: 'en' | 'my', persisted. Flip once — every localized
/// widget rebuilds via [localeProvider].
class LocaleNotifier extends StateNotifier<String> {
  final SecureStorageService _store;
  LocaleNotifier(this._store) : super('en') {
    // Guarded: a denied keychain read (sandboxed Linux, first launch)
    // must fall back to English, never crash boot with an async error.
    _store.readLocale().then((v) {
      if ((v == 'en' || v == 'my') && v != state) {
        state = v!;
        Intl.defaultLocale = v;
      }
    }).catchError((e) {
      if (kDebugMode) debugPrint('Locale restore failed: $e');
    });
  }

  Future<void> set(String code) async {
    if (code != 'en' && code != 'my') return;
    state = code;
    Intl.defaultLocale = code;
    await _store.saveLocale(code);
  }

  Future<void> toggle() => set(state == 'en' ? 'my' : 'en');
}

final localeProvider = StateNotifierProvider<LocaleNotifier, String>((ref) {
  return LocaleNotifier(ref.watch(secureStorageProvider));
});

/// App appearance: follows the OS until the user flips the toggle, then the
/// explicit light/dark choice is persisted.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    ref.watch(secureStorageProvider).readTheme().then((v) {
      if (v == 'light') state = ThemeMode.light;
      if (v == 'dark') state = ThemeMode.dark;
    }).catchError((e) {
      if (kDebugMode) debugPrint('Theme restore failed: $e');
    });
    return ThemeMode.system;
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(secureStorageProvider).saveTheme(mode == ThemeMode.dark ? 'dark' : 'light');
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
