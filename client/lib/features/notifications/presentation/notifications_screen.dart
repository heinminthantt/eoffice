import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../data/notification_provider.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _markRead(WidgetRef ref, NotificationItem n) async {
    final dio = ref.read(dioClientProvider);
    final res = await dio.post('/notifications/${n.publicId}/read');
    // Dio passes <500 through: a 404/403 here used to look like success and
    // the UI marked the item read anyway. Only refresh on a real success.
    if ((res.statusCode ?? 0) >= 400) return;
    ref.invalidate(notifPropsProvider);
    ref.invalidate(notifProvider);
    ref.invalidate(unreadCountProvider);
  }

  Future<void> _markAll(WidgetRef ref) async {
    final dio = ref.read(dioClientProvider);
    final res = await dio.post('/notifications/read-all');
    if ((res.statusCode ?? 0) >= 400) return;
    ref.invalidate(notifPropsProvider);
    ref.invalidate(notifProvider);
    ref.invalidate(unreadCountProvider);
  }

  Future<void> _openNotification(BuildContext context, WidgetRef ref, NotificationItem n) async {
    if (n.documentPublicId == null) return;
    if (!n.isRead) await _markRead(ref, n);
    if (context.mounted) {
      context.go('/documents/${n.documentPublicId}');
    }
  }

  String _formatDate(DateTime dt) {
    return DateFormat('M/d/yyyy, h:mm a').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notifProvider);
    final t = context.gov;

    // One CustomScrollView: previously a shrinkWrap ListView.separated sat
    // inside a SingleChildScrollView, forcing every item to build and lay
    // out up front. Items are now a lazy SliverList; the card border is
    // drawn per item (top on the first, sides on all, bottom on each —
    // doubling as the old 1px separator).
    return ColoredBox(
      color: t.canvas,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GovPageHeader(
                  title: 'Notifications',
                  subtitle: 'Reviews, returns, and updates.',
                  action: GovButton.secondary(
                    onPressed: () => _markAll(ref),
                    child: Text(AppLocalizations.of(context)!.markAllReadB),
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
          async.when<Widget>(
            loading: () => const SliverToBoxAdapter(child: GovListSkeleton(rows: 4)),
            error: (e, _) => SliverToBoxAdapter(
              child: GovErrorView(message: e.toString(), onRetry: () => ref.refresh(notifProvider)),
            ),
            data: (list) {
              if (list.isEmpty) {
                return const SliverToBoxAdapter(
                  child: GovEmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'No notifications',
                    subtitle: 'You’re all caught up. New activity will appear here.',
                  ),
                );
              }
              return SliverList.builder(
                itemCount: list.length,
                itemBuilder: (ctx, i) => _item(context, ref, list[i],
                    first: i == 0, last: i == list.length - 1),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, WidgetRef ref, NotificationItem n,
      {required bool first, required bool last}) {
    final t = context.gov;
    final isUnread = !n.isRead;

    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: first ? const Radius.circular(8) : Radius.zero,
        bottom: last ? const Radius.circular(8) : Radius.zero,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: t.surface,
          border: Border(
            left: BorderSide(color: t.border),
            right: BorderSide(color: t.border),
            top: first ? BorderSide(color: t.border) : BorderSide.none,
            bottom: BorderSide(color: t.border),
          ),
        ),
        child: Material(
          color: isUnread ? t.accentSoft : Colors.transparent,
          child: InkWell(
            onTap: n.documentPublicId != null ? () => _openNotification(context, ref, n) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (isUnread) ...[
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: t.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                n.title,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
                                  color: isUnread ? t.ink : t.ink2,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          n.message,
                          style: TextStyle(fontSize: 12.5, color: t.ink2),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatDate(n.createdAt),
                          style: TextStyle(fontSize: 11, color: t.ink3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Row(
                    children: [
                      if (n.documentPublicId != null) ...[
                        InkWell(
                          onTap: () => _openNotification(context, ref, n),
                          child: Text(
                            AppLocalizations.of(context)!.viewB,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: t.accentDeep,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      if (isUnread)
                        InkWell(
                          onTap: () => _markRead(ref, n),
                          child: Text(
                            AppLocalizations.of(context)!.markReadB,
                            style: TextStyle(fontSize: 12.5, color: t.ink3),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
