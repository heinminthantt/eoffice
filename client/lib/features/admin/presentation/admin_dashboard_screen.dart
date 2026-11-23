import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/providers.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';

final adminStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final dio = ref.watch(dioClientProvider);
  final res = await dio.get('/admin/inbox');
  final props = DioClient.props(res);
  final viewCounts = govAsMap(props['viewCounts']);
  final unread = (props['unreadNotificationsCount'] as num?)?.toInt() ?? 0;
  final grouped = govAsMap(props['groupedDocuments']);
  final totalVisible = grouped.values.fold<int>(0, (s, docs) => s + govAsList(docs).length);

  return {
    'total_documents': totalVisible,
    'pending_review': viewCounts['action'] ?? 0,
    'reviewed_today': viewCounts['archive'] ?? 0,
    'unread_notifications': unread,
  };
});

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    final async = ref.watch(adminStatsProvider);

    return ListView(
      padding: const EdgeInsets.only(top: 4, bottom: 40),
      children: [
        GovPageHeader(
          title: l10n.dashTitle,
          subtitle: l10n.dashSub,
        ),
        const SizedBox(height: 18),

        // 4 stats — column count follows the content width so tablets
        // get 2×2 and phones get 1-up instead of a squeezed 4-up row.
        async.when(
          loading: () => const GovListSkeleton(rows: 2),
          error: (e, _) => GovErrorView(
            message: e.toString(),
            onRetry: () => ref.refresh(adminStatsProvider),
          ),
          data: (stats) {
            return LayoutBuilder(
              builder: (context, c) {
                final cols = GovBreakpoints.columns(c.maxWidth, 1, 2, 4);
                final cards = [
                  _StatData(Icons.folder_rounded, l10n.statTotal, '${stats['total_documents'] ?? 0}', t.ink2, () => context.go('/documents')),
                  _StatData(Icons.pending_actions_outlined, l10n.statPending, '${stats['pending_review'] ?? 0}', t.accent, () => context.go('/admin/inbox')),
                  _StatData(Icons.verified_outlined, l10n.statReviewed, '${stats['reviewed_today'] ?? 0}', t.positive, () => context.go('/admin/inbox')),
                  _StatData(Icons.notifications_rounded, l10n.statUnread, '${stats['unread_notifications'] ?? 0}', t.danger, () => context.go('/notifications')),
                ];
                if (cols == 1) {
                  return Column(
                    children: [for (final s in cards) Padding(padding: const EdgeInsets.only(bottom: 10), child: _statCard(s))],
                  );
                }
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final s in cards)
                      SizedBox(
                        width: (c.maxWidth - 12 * (cols - 1)) / cols,
                        child: _statCard(s),
                      ),
                  ],
                );
              },
            );
          },
        ),
        const SizedBox(height: 20),

        // Action buttons
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: () => context.go('/admin/inbox'),
              icon: const Icon(Icons.inbox_outlined, size: 19),
              label: Text(l10n.openInbox),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/admin/categories'),
              icon: const Icon(Icons.label_outline_rounded, size: 19),
              label: Text(l10n.catT),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statCard(_StatData s) {
    return GovStatCard(
      icon: s.icon,
      label: s.label,
      count: int.tryParse(s.value) ?? 0,
      tint: s.tint,
      onTap: s.onTap,
    );
  }
}

class _StatData {
  final IconData icon;
  final String label;
  final String value;
  final Color tint;
  final VoidCallback onTap;
  const _StatData(this.icon, this.label, this.value, this.tint, this.onTap);
}
