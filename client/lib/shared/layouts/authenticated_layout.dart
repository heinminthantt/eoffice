import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app.dart';
import '../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../features/notifications/data/notification_provider.dart';
import '../../../l10n/app_localizations.dart';
import '../widgets/lang_toggle.dart';
import '../widgets/theme_toggle.dart';

class _NavTarget {
  final IconData icon;
  final IconData activeIcon;
  final String labelKey;
  final String path;
  final List<String> prefixes;
  final bool exact;
  const _NavTarget({required this.icon, required this.activeIcon, required this.labelKey, required this.path, this.prefixes = const [], this.exact = false});

  bool get showsBadge => path == '/notifications' || path == '/admin/inbox';

  String tr(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return switch (labelKey) {
      'home' => l10n.navHome,
      'documents' => l10n.navDocuments,
      'new' => l10n.navNew,
      'alerts' => l10n.navAlerts,
      'inbox' => l10n.navInbox,
      'dashboard' => l10n.navDashboard,
      'share' => l10n.navShare,
      'users' => l10n.navUsers,
      'departments' => l10n.deptT,
      _ => labelKey,
    };
  }
}

List<_NavTarget> _targetsFor(String role) {
  // System admin: accounts + departments + assignments — no review queue.
  if (role == 'system_admin') {
    return const [
      _NavTarget(icon: Icons.group_outlined, activeIcon: Icons.group_rounded, labelKey: 'users', path: '/admin/users', prefixes: ['/admin/users']),
      _NavTarget(icon: Icons.account_balance_outlined, activeIcon: Icons.account_balance_rounded, labelKey: 'departments', path: '/admin/departments', prefixes: ['/admin/departments']),
      _NavTarget(icon: Icons.notifications_outlined, activeIcon: Icons.notifications_rounded, labelKey: 'alerts', path: '/notifications', prefixes: ['/notifications']),
    ];
  }
  if (role == 'admin') {
    return const [
      _NavTarget(icon: Icons.inbox_outlined, activeIcon: Icons.inbox_rounded, labelKey: 'inbox', path: '/admin/inbox', prefixes: ['/admin/inbox']),
      _NavTarget(icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard_rounded, labelKey: 'dashboard', path: '/admin/dashboard', prefixes: ['/admin/dashboard', '/admin']),
      _NavTarget(icon: Icons.folder_outlined, activeIcon: Icons.folder_rounded, labelKey: 'documents', path: '/documents', prefixes: ['/documents']),
      _NavTarget(icon: Icons.campaign_outlined, activeIcon: Icons.campaign_rounded, labelKey: 'share', path: '/admin/broadcast', prefixes: ['/admin/broadcast']),
      _NavTarget(icon: Icons.notifications_outlined, activeIcon: Icons.notifications_rounded, labelKey: 'alerts', path: '/notifications', prefixes: ['/notifications']),
    ];
  }
  return const [
    _NavTarget(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, labelKey: 'home', path: '/', exact: true),
    _NavTarget(icon: Icons.folder_outlined, activeIcon: Icons.folder_rounded, labelKey: 'documents', path: '/documents', prefixes: ['/documents']),
    _NavTarget(icon: Icons.add_circle_outline, activeIcon: Icons.add_circle_rounded, labelKey: 'new', path: '/documents/create', prefixes: ['/documents/create']),
    _NavTarget(icon: Icons.notifications_outlined, activeIcon: Icons.notifications_rounded, labelKey: 'alerts', path: '/notifications', prefixes: ['/notifications']),
  ];
}

class AuthenticatedLayout extends ConsumerStatefulWidget {
  final Widget child;
  final String currentPath;

  const AuthenticatedLayout({super.key, required this.child, required this.currentPath});

  @override
  ConsumerState<AuthenticatedLayout> createState() => _AuthenticatedLayoutState();
}

class _AuthenticatedLayoutState extends ConsumerState<AuthenticatedLayout> {
  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  int _matchLength(_NavTarget t, String url) {
    if (t.exact) return url == t.path ? t.path.length : -1;
    if (url == t.path) return t.path.length;
    var best = -1;
    for (final p in t.prefixes) {
      if (url == p || url.startsWith('$p/')) {
        if (p.length > best) best = p.length;
      }
    }
    return best;
  }

  int _activeIndex(List<_NavTarget> targets) {
    var bestIdx = 0;
    var bestLen = -1;
    for (var i = 0; i < targets.length; i++) {
      final len = _matchLength(targets[i], widget.currentPath);
      if (len > bestLen) {
        bestLen = len;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  void _security() => context.go('/settings/security');

  Future<void> _logout() async {
    await ref.read(authRepoProvider).logout();
    // ponytail: same leak in reverse — clear cached user + notifications
    // so the next login never flashes the previous account's Alerts.
    ref.invalidate(roleProvider);
    ref.invalidate(userNameProvider);
    ref.invalidate(notifPropsProvider);
    ref.invalidate(notifProvider);
    ref.invalidate(unreadCountProvider);
    appAuthGate.clear();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(roleProvider).valueOrNull ?? 'uploader';
    final targets = _targetsFor(role);
    final userName = ref.watch(userNameProvider).valueOrNull ?? switch (role) {
      'admin' => 'Admin User',
      'system_admin' => 'System Admin',
      _ => 'Standard User',
    };
    // Keep the last known count while the badge refetches after a mark-read:
    // valueOrNull alone is null during reload, which hid the badge entirely
    // (2 -> 0) instead of decrementing (2 -> 1).
    final unreadAsync = ref.watch(unreadCountProvider);
    final unreadCount = unreadAsync.valueOrNull ?? unreadAsync.unwrapPrevious().valueOrNull ?? 0;
    final textScale = ref.watch(textScaleProvider.notifier);
    final activeIdx = _activeIndex(targets);

    return LayoutBuilder(
      builder: (context, constraints) {
        final form = GovBreakpoints.of(constraints.maxWidth);
        final go = (int i) => context.go(targets[i].path);

        switch (form) {
          case GovFormFactor.compact:
            return _phoneScaffold(targets, activeIdx, unreadCount, textScale, go);
          case GovFormFactor.medium:
            // Tablets + small windows: slim rail saves ~170px vs sidebar,
            // labels stay visible so non-tech users aren't guessing icons.
            return Scaffold(
              backgroundColor: context.gov.canvas,
              body: Row(
                children: [
                  _GovRail(targets: targets, activeIdx: activeIdx, unreadCount: unreadCount, onTap: go),
                  Expanded(
                    child: Column(
                      children: [
                        _TopBar(userName: userName, initials: _getInitials(userName), role: role, onLogout: _logout, onSecurity: _security, compact: true),
                        Expanded(child: _ContentArea(currentPath: widget.currentPath, child: widget.child)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          case GovFormFactor.expanded:
            return Scaffold(
              backgroundColor: context.gov.canvas,
              body: Row(
                children: [
                  _Sidebar(
                    targets: targets,
                    activeIdx: activeIdx,
                    unreadCount: unreadCount,
                    textScaleLabel: textScale.label,
                    onCycleText: textScale.cycle,
                    onTap: (t) => context.go(t.path),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        _TopBar(userName: userName, initials: _getInitials(userName), role: role, onLogout: _logout, onSecurity: _security, compact: false),
                        Expanded(child: _ContentArea(currentPath: widget.currentPath, child: widget.child)),
                      ],
                    ),
                  ),
                ],
              ),
            );
        }
      },
    );
  }

  Widget _phoneScaffold(
    List<_NavTarget> targets,
    int activeIdx,
    int unreadCount,
    TextScaleNotifier textScale,
    ValueChanged<int> go,
  ) {
    final t = context.gov;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: t.canvas,
      appBar: AppBar(
        titleSpacing: 16,
        title: const GovWordmark(fontSize: 15),
        actions: [
          const LangToggle(compact: true),
          const ThemeToggle(compact: true),
          _TextSizeChip(label: textScale.label, onTap: textScale.cycle, light: false),
          IconButton(icon: Icon(Icons.lock_outline_rounded, size: 20, color: t.ink3), tooltip: l10n.securityT, onPressed: _security),
          IconButton(icon: Icon(Icons.logout_rounded, size: 20, color: t.ink3), tooltip: l10n.logoutT, onPressed: _logout),
          const SizedBox(width: 4),
        ],
      ),
      // Screens scroll themselves; no wrapper scroll = no jank. The 16px
      // well mirrors the old mobile padding the shell used to provide.
      // ponytail: no AnimatedSwitcher here — govPage is the single route
      // transition; a second nested fade composited two pages per frame.
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: KeyedSubtree(key: ValueKey(widget.currentPath), child: widget.child),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: t.surface,
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          child: NavigationBar(
            selectedIndex: activeIdx.clamp(0, targets.length - 1),
            onDestinationSelected: go,
            height: 64,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              for (final t2 in targets)
                NavigationDestination(
                  icon: _BadgedIcon(icon: t2.icon, target: t2, unreadCount: unreadCount),
                  selectedIcon: _BadgedIcon(icon: t2.activeIcon, target: t2, unreadCount: unreadCount, selected: true),
                  label: t2.tr(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared content well: tier-aware padding + max width, animated on nav.
class _ContentArea extends StatelessWidget {
  final String currentPath;
  final Widget child;
  const _ContentArea({required this.currentPath, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final pad = GovBreakpoints.contentPadding(c.maxWidth);
        final maxW = GovBreakpoints.contentMaxWidth(c.maxWidth);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW),
            child: Padding(
              padding: EdgeInsets.fromLTRB(pad, 16, pad, 0),
              child: KeyedSubtree(key: ValueKey(currentPath), child: child),
            ),
          ),
        );
      },
    );
  }
}

class _BadgedIcon extends StatelessWidget {
  final IconData icon;
  final _NavTarget target;
  final int unreadCount;
  final bool selected;
  const _BadgedIcon({required this.icon, required this.target, required this.unreadCount, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final show = target.showsBadge && unreadCount > 0;
    final color = selected ? t.sidebarActiveFg : t.ink3;
    if (!show) {
      return Icon(icon, color: color, size: 20);
    }
    // Facebook-style red count pill riding the bell's top-right corner.
    return Badge(
      isLabelVisible: true,
      label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
      offset: const Offset(8, -4),
      child: Icon(icon, color: color, size: 20),
    );
  }
}

/// Slim labeled rail for tablets / small windows.
class _GovRail extends StatelessWidget {
  final List<_NavTarget> targets;
  final int activeIdx;
  final int unreadCount;
  final ValueChanged<int> onTap;
  const _GovRail({required this.targets, required this.activeIdx, required this.unreadCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return Container(
      decoration: BoxDecoration(
        color: t.sidebarBg,
        border: Border(right: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        child: NavigationRail(
          selectedIndex: activeIdx.clamp(0, targets.length - 1),
          onDestinationSelected: onTap,
          labelType: NavigationRailLabelType.all,
          minWidth: 72,
          leading: const Padding(padding: EdgeInsets.only(top: 10, bottom: 10), child: GovWordmark(fontSize: 12, compact: true)),
          indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          destinations: [
            for (final t2 in targets)
              NavigationRailDestination(
                icon: _BadgedIcon(icon: t2.icon, target: t2, unreadCount: unreadCount),
                selectedIcon: _BadgedIcon(icon: t2.activeIcon, target: t2, unreadCount: unreadCount, selected: true),
                label: Text(t2.tr(context)),
              ),
          ],
        ),
      ),
    );
  }
}

class _TextSizeChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool light;
  const _TextSizeChip({required this.label, required this.onTap, required this.light});

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: light ? Colors.white.withValues(alpha: 0.25) : t.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.format_size_rounded, size: 14, color: light ? Colors.white70 : t.ink3),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: light ? Colors.white : t.ink2)),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final String userName;
  final String initials;
  final String role;
  final VoidCallback onLogout;
  final VoidCallback onSecurity;
  final bool compact;
  const _TopBar({required this.userName, required this.initials, required this.role, required this.onLogout, required this.onSecurity, required this.compact});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    return Container(
      height: 44,
      padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 20),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          if (!compact)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(4)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shield_outlined, size: 13, color: t.accentDeep),
                  const SizedBox(width: 5),
                  Text(l10n.officialOnly, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: t.accentDeep)),
                ],
              ),
            ),
          const Spacer(),
          const LangToggle(compact: true),
          const SizedBox(width: 10),
          const ThemeToggle(compact: true),
          const SizedBox(width: 10),
          Container(
            width: 26, height: 26,
            decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(initials, style: TextStyle(color: t.onAccent, fontSize: 11, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          if (!compact)
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(userName, style: TextStyle(fontSize: 13, color: t.ink, fontWeight: FontWeight.w600)),
                Text(switch (role) {
                  'admin' => l10n.roleAdmin,
                  'system_admin' => l10n.roleSystem,
                  _ => l10n.roleUploader,
                }.toUpperCase(), style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: t.ink3)),
              ],
            )
          else
            Flexible(
              child: Text(userName, style: TextStyle(fontSize: 13, color: t.ink, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
            ),
          const SizedBox(width: 4),
          IconButton(icon: Icon(Icons.lock_outline_rounded, size: 18, color: t.ink3), tooltip: l10n.securityT, onPressed: onSecurity),
          IconButton(icon: Icon(Icons.logout_rounded, size: 18, color: t.ink3), tooltip: l10n.logoutT, onPressed: onLogout),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final List<_NavTarget> targets;
  final int activeIdx;
  final int unreadCount;
  final String textScaleLabel;
  final VoidCallback onCycleText;
  final ValueChanged<_NavTarget> onTap;

  const _Sidebar({required this.targets, required this.activeIdx, required this.unreadCount, required this.textScaleLabel, required this.onCycleText, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: t.sidebarBg,
        border: Border(right: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: GovWordmark(fontSize: 16),
              ),
            ),
            const Divider(),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: targets.length,
                itemBuilder: (context, i) {
                  final t2 = targets[i];
                  final active = i == activeIdx;
                  final showBadge = t2.showsBadge && unreadCount > 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Material(
                      color: active ? t.sidebarActive : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      child: InkWell(
                        onTap: () => onTap(t2),
                        borderRadius: BorderRadius.circular(6),
                        hoverColor: t.sidebarHover,
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            children: [
                              Icon(active ? t2.activeIcon : t2.icon, size: 18, color: active ? t.sidebarActiveFg : t.ink3),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(t2.tr(context), style: TextStyle(color: active ? t.sidebarActiveFg : t.ink2, fontSize: 13, fontWeight: active ? FontWeight.w600 : FontWeight.w500)),
                              ),
                              if (showBadge)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: active ? t.accent : t.danger,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(unreadCount > 99 ? '99+' : '$unreadCount',
                                      style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TextSizeChip(label: 'Text size · $textScaleLabel', onTap: onCycleText, light: false),
                  const SizedBox(height: 8),
                  const ThemeToggle(),
                  const SizedBox(height: 8),
                  const LangToggle(),
                  const SizedBox(height: 8),
                  Text(AppLocalizations.of(context)!.internalOnly, style: TextStyle(color: t.ink3, fontSize: 10)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
