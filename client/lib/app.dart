import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'l10n/app_localizations.dart';
import 'core/config/app_config.dart';
import 'core/di/providers.dart';
import 'core/security/jailbreak_service.dart';
import 'core/theme/gov_theme.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/otp_screen.dart';
import 'features/auth/presentation/forgot_password_screen.dart';
import 'features/auth/presentation/security_screen.dart';
import 'features/vpn/presentation/my_vpn_screen.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/documents/presentation/document_list_screen.dart';
import 'features/documents/presentation/document_detail_screen.dart';
import 'features/documents/presentation/document_create_screen.dart';
import 'features/documents/presentation/document_edit_screen.dart';
import 'features/documents/data/document_model.dart';
import 'features/pdf_viewer/presentation/pdf_viewer_screen.dart';
import 'features/admin/presentation/inbox_screen.dart';
import 'features/admin/presentation/broadcast_screen.dart';
import 'features/admin/presentation/users_screen.dart';
import 'features/admin/presentation/categories_screen.dart';
import 'features/admin/presentation/departments_screen.dart';
import 'features/admin/presentation/admin_dashboard_screen.dart';
import 'features/notifications/presentation/notifications_screen.dart';
import 'shared/layouts/authenticated_layout.dart';
import 'shared/widgets/secure_screen_wrapper.dart';

class SecureDocApp extends ConsumerStatefulWidget {
  final AppConfig config;
  const SecureDocApp({super.key, required this.config});
  @override
  ConsumerState<SecureDocApp> createState() => _SecureDocAppState();
}

/// Global auth gate — GoRouter redirect reads this synchronously.
/// Login/logout refresh it so deep links can't bypass auth.
final appAuthGate = _AuthStatus();

class _AuthStatus extends ChangeNotifier {
  bool checked = false;
  bool loggedIn = false;
  String? role;
  void notify() => notifyListeners();

  /// Landing page per role: reviewers open the queue, sysadmins the
  /// accounts page, uploaders the dashboard.
  String get home => switch (role) {
        'admin' => '/admin/inbox',
        'system_admin' => '/admin/users',
        _ => '/',
      };
  Future<void> refresh(WidgetRef ref) async {
    try {
      final store = ref.read(secureStorageProvider);
      loggedIn = await store.isLoggedIn();
      role = loggedIn ? await store.readRole() : null;
    } catch (e) {
      if (kDebugMode) debugPrint('Auth gate refresh failed: $e');
      loggedIn = false;
    }
    checked = true;
    notifyListeners();
  }

  void clear() {
    loggedIn = false;
    role = null;
    checked = true;
    notifyListeners();
  }
}

class _SecureDocAppState extends ConsumerState<SecureDocApp> {
  late final GoRouter _router;
  bool _blocked = false;

  @override
  void initState() {
    super.initState();
    appAuthGate.refresh(ref);
    SecurityHardening.isCompromised().then((comp) {
      if (comp && mounted) {
        setState(() => _blocked = true);
        appAuthGate.notify();
      }
    });

    _router = GoRouter(
      initialLocation: '/login',
      refreshListenable: appAuthGate,
      redirect: (context, state) {
        final loc = state.matchedLocation;
        if (_blocked && loc != '/blocked') return '/blocked';
        if (!appAuthGate.checked) return null;
        final loggedIn = appAuthGate.loggedIn;
        final role = appAuthGate.role;
        const publicAuth = ['/login', '/otp', '/forgot-password'];
        if (!loggedIn && !publicAuth.contains(loc) && loc != '/blocked') return '/login';
        if (loggedIn && publicAuth.contains(loc)) return appAuthGate.home;
        // Admin area: reviewers + sysadmins only, each fenced to their pages.
        // Departments moved to the system gate (sysadmins manage structure).
        const sysadminPaths = ['/admin/users', '/admin/departments'];
        if (loc.startsWith('/admin')) {
          if (role != 'admin' && role != 'system_admin') return '/';
          final sysOnly = sysadminPaths.any((p) => loc == p || loc.startsWith('$p/'));
          if (sysOnly && role != 'system_admin') return appAuthGate.home;
          if (role == 'system_admin' && !sysOnly && !loc.startsWith('/notifications') && loc != '/settings/security') {
            return '/admin/users';
          }
          return null;
        }
        if (role == 'system_admin' && (loc == '/' || loc.startsWith('/documents'))) {
          return '/admin/users';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/blocked',
          pageBuilder: (c, s) => govPage(
              key: s.pageKey,
              child: Scaffold(
                  body: Center(
                      child: Text(AppLocalizations.of(c)!.blockedDev)))),
        ),
        // Unauthenticated routes (login flow)
        GoRoute(
          path: '/login',
          pageBuilder: (c, s) => govPage(key: s.pageKey, child: const LoginScreen()),
        ),
        GoRoute(
          path: '/otp',
          pageBuilder: (c, s) {
            final extra = s.extra as Map<String, dynamic>?;
            final token = extra?['challengeToken'];
            return govPage(key: s.pageKey, child: OtpScreen(challengeToken: token is String ? token : null));
          },
        ),
        GoRoute(
          path: '/forgot-password',
          pageBuilder: (c, s) => govPage(key: s.pageKey, child: const ForgotPasswordScreen()),
        ),

        // Authenticated shell routes wrapped with persistent layout & sidebar
        ShellRoute(
          builder: (context, state, child) => AuthenticatedLayout(
            currentPath: state.matchedLocation,
            child: child,
          ),
          routes: [
            GoRoute(
              path: '/',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const DashboardScreen()),
            ),
            GoRoute(
              path: '/admin',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const AdminDashboardScreen()),
            ),
            GoRoute(
              path: '/admin/dashboard',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const AdminDashboardScreen()),
            ),
            GoRoute(
              path: '/documents',
              pageBuilder: (c, s) {
                final status = s.uri.queryParameters['status'];
                return govPage(key: s.pageKey, child: DocumentListScreen(initialStatus: status));
              },
            ),
            GoRoute(
              path: '/documents/create',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const DocumentCreateScreen()),
            ),
            GoRoute(
              path: '/documents/:publicId/edit',
              pageBuilder: (c, s) {
                final id = s.pathParameters['publicId']!;
                final extra = s.extra as DocumentModel?;
                return govPage(key: s.pageKey, child: DocumentEditScreen(publicId: id, initial: extra));
              },
            ),
            GoRoute(
              path: '/documents/:publicId',
              pageBuilder: (c, s) {
                final id = s.pathParameters['publicId']!;
                final extra = s.extra as DocumentModel?;
                return govPage(key: s.pageKey, child: DocumentDetailScreen(publicId: id, initial: extra));
              },
            ),
            GoRoute(
              path: '/admin/inbox',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const InboxScreen()),
            ),
            GoRoute(
              path: '/admin/users',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const UsersScreen()),
            ),
            GoRoute(
              path: '/admin/broadcast',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const BroadcastScreen()),
            ),
            GoRoute(
              path: '/admin/categories',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const CategoriesScreen()),
            ),
            GoRoute(
              path: '/admin/departments',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const DepartmentsScreen()),
            ),
            GoRoute(
              path: '/notifications',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const NotificationsScreen()),
            ),
            GoRoute(
              path: '/settings/security',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const SecurityScreen()),
            ),
            GoRoute(
              path: '/settings/vpn',
              pageBuilder: (c, s) => govPage(key: s.pageKey, child: const MyVpnScreen()),
            ),
          ],
        ),

        // Standalone full-screen PDF viewer & review routes
        GoRoute(
          path: '/documents/:publicId/viewer',
          pageBuilder: (c, s) {
            final id = s.pathParameters['publicId']!;
            final extra = s.extra as Map<String, dynamic>?;
            final bytes = extra?['bytes'] as Uint8List?;
            final title = extra?['title'] as String? ?? 'PDF Viewer';
            return govPage(key: s.pageKey, child: PdfViewerScreen(publicId: id, initialBytes: bytes, documentTitle: title));
          },
        ),
        GoRoute(
          path: '/admin/documents/:publicId/review',
          pageBuilder: (c, s) {
            final id = s.pathParameters['publicId']!;
            final extra = s.extra as Map<String, dynamic>?;
            final bytes = extra?['bytes'] as Uint8List?;
            final title = extra?['title'] as String? ?? 'Review';
            return govPage(key: s.pageKey, child: PdfViewerScreen(publicId: id, initialBytes: bytes, documentTitle: title, showAnnotations: true));
          },
        ),
      ],
    );
  }

  void _onIdle() async {
    // Real logout, same path as the manual logout button: POST /logout,
    // clear cookies and secure storage server-side session included.
    // (Previously this only cleared local storage and routed to /login,
    // leaving the server session and session cookies alive on the device.)
    try {
      await ref.read(authRepoProvider).logout();
    } catch (e) {
      // Idle logout proceeds even if the server logout call fails.
      if (kDebugMode) debugPrint('Idle-timeout logout failed: $e');
    }
    appAuthGate.clear();
    _router.go('/login');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.sessionTimeout)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final localeCode = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: widget.config.appName,
      debugShowCheckedModeBanner: false,
      // FPS graphs (UI + GPU threads): flutter run --dart-define=PERF_OVERLAY=true
      showPerformanceOverlay: const bool.fromEnvironment('PERF_OVERLAY'),
      theme: GovTheme.lightTheme,
      darkTheme: GovTheme.darkTheme,
      themeMode: themeMode,
      locale: Locale(localeCode),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: _router,
      builder: (ctx, child) => SecureScreenWrapper(config: widget.config, onIdleTimeout: _onIdle, child: child!),
    );
  }
}
