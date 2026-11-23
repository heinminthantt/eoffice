import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/di/providers.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../documents/data/document_model.dart';

final dashboardProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final dio = ref.watch(dioClientProvider);
  final res = await dio.get('/');
  return DioClient.props(res);
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _greeting(AppLocalizations l10n) {
    final h = DateTime.now().hour;
    if (h < 12) return l10n.greetMorning;
    if (h < 17) return l10n.greetAfternoon;
    return l10n.greetEvening;
  }

  String _formatToday() {
    return DateFormat('EEEE, MMMM d, y').format(DateTime.now());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dashboardProvider);
    final t = context.gov;

    return ColoredBox(
      color: t.canvas,
      child: async.when(
      loading: () => ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: const [
          GovSkeleton(width: 220, height: 26, radius: 8),
          SizedBox(height: 8),
          GovSkeleton(width: 300, height: 14),
          SizedBox(height: 20),
          GovSkeleton(height: 96, radius: 16),
          SizedBox(height: 12),
          GovListSkeleton(rows: 4),
        ],
      ),
      error: (e, _) => ListView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        children: [GovErrorView(message: e.toString(), onRetry: () => ref.refresh(dashboardProvider))],
      ),
        data: (data) => _buildContent(context, ref, data),
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, Map<String, dynamic> data) {
    final l10n = AppLocalizations.of(context)!;
    // The backend serializes empty PHP arrays as JSON [] — any object that
    // arrives as a List would crash a hard `as Map` cast ("List<dynamic>
    // is not a subtype of Map<String, dynamic>"). Coerce defensively.
    final authUser = _asMap(_asMap(data['auth'])['user']);
    final userName = (authUser['name'] ?? 'there').toString();
    final firstName = userName.trim().split(' ').firstWhere((e) => e.isNotEmpty, orElse: () => 'there');
    final stats = _asMap(data['stats']);
    final recent = _recentCache[data] ??= _parseRecent(data);

    final drafts = (stats['drafts'] as num?)?.toInt() ?? 0;
    final underReview = (stats['under_review'] as num?)?.toInt() ?? 0;
    final reviewed = (stats['reviewed'] as num?)?.toInt() ?? 0;
    final unreadCount = (stats['unread_notifications'] as num?)?.toInt() ?? 0;

    final gov = context.gov;
    return RefreshIndicator(
      color: gov.accent,
      onRefresh: () => ref.refresh(dashboardProvider.future),
      child: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 40),
        children: [
          GovPageHeader(
            title: '${_greeting(l10n)}, $firstName',
            subtitle: '${_formatToday()} — ${l10n.todaySub}',
          ),
          const SizedBox(height: 18),

          // One unmissable primary action (non-tech friendly)
          _UploadCta(onTap: () => context.go('/documents/create')),
          const SizedBox(height: 12),

          // Status at a glance — wraps on narrow screens
          LayoutBuilder(
            builder: (context, c) {
              final narrow = GovBreakpoints.of(c.maxWidth) == GovFormFactor.compact;
              final cards = [
                GovStatCard(icon: Icons.edit_note_outlined, label: 'Drafts to finish', count: drafts, tint: gov.ink2, onTap: () => context.go('/documents?status=DRAFT')),
                GovStatCard(icon: Icons.hourglass_top_rounded, label: 'With the reviewer', count: underReview, tint: gov.accent, onTap: () => context.go('/documents?status=UNDER_REVIEW')),
                GovStatCard(icon: Icons.verified_outlined, label: 'Reviewed & returned', count: reviewed, tint: gov.positive, onTap: () => context.go('/documents?status=REVIEWED')),
              ];
              if (narrow) {
                return Column(children: [for (final w in cards) Padding(padding: const EdgeInsets.only(bottom: 10), child: w)]);
              }
              return Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[2]),
                ],
              );
            },
          ),
          const SizedBox(height: 24),

          GovSectionLabel(
            'Recent documents',
            trailing: TextButton(
              onPressed: () => context.go('/documents'),
              child: Row(mainAxisSize: MainAxisSize.min, children: [Text(AppLocalizations.of(context)!.viewAll), SizedBox(width: 2), Icon(Icons.arrow_forward_rounded, size: 16)]),
            ),
          ),
          const SizedBox(height: 10),

          if (recent.isEmpty)
            GovEmptyState(
              icon: Icons.folder_open_outlined,
              title: 'No documents yet',
              subtitle: 'Upload your first PDF and it will appear here.',
              actionLabel: 'Upload a document',
              onAction: () => context.go('/documents/create'),
            )
          else
            // Short list (≤10): plain Column beats nested builders for
            // smoothness; each tile is repaint-isolated.
            Column(
              children: [
                for (final doc in recent)
                  RepaintBoundary(
                    child: GovDocTile(
                      title: doc.title,
                      documentNumber: doc.documentNumber,
                      meta: '${doc.categoryName} · v${doc.versionNumber ?? 1}',
                      status: doc.status,
                      onTap: () => context.go('/documents/${doc.publicId}'),
                    ),
                  ),
              ],
            ),

          if (unreadCount > 0) ...[
            const SizedBox(height: 16),
            GovCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(color: gov.accentSoft, borderRadius: BorderRadius.circular(6)),
                    child: Icon(Icons.notifications_rounded, color: gov.accentDeep, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.unreadN(unreadCount),
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: gov.ink)),
                        Text('Reviews and returns show up here first.', style: TextStyle(fontSize: 12, color: gov.ink2)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(onPressed: () => context.go('/notifications'), child: Text(AppLocalizations.of(context)!.openB)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UploadCta extends StatelessWidget {
  final VoidCallback onTap;
  const _UploadCta({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return Material(
      color: t.accent,
      borderRadius: BorderRadius.circular(GovSpace.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(GovSpace.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(color: t.onAccent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
                child: Icon(Icons.cloud_upload_outlined, color: t.onAccent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Upload a new document', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.onAccent)),
                    const SizedBox(height: 1),
                    Text('PDF up to 50 MB — takes about a minute', style: TextStyle(fontSize: 12, color: t.onAccent.withValues(alpha: 0.75))),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: t.onAccent, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Parsed recent-documents per response-map identity: _buildContent runs
/// on every build, and re-parsing the same payload each time was pure waste.
/// The provider hands a fresh map per fetch, so identity is a safe key.
final _recentCache = Expando<List<DocumentModel>>('dashboardRecent');

List<DocumentModel> _parseRecent(Map<String, dynamic> data) {
  final recentRaw = _asList(data['recentDocuments']).isNotEmpty
      ? _asList(data['recentDocuments'])
      : _asList(data['recent']);
  return recentRaw
      .whereType<Map>()
      .map((e) => DocumentModel.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}

/// Backend serializes empty PHP arrays as JSON [] instead of {} —
/// treat any non-map (or null) as an empty map so casts never throw.
Map<String, dynamic> _asMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  return <String, dynamic>{};
}

/// Unwrap a list from plain lists, `{data: [...]}` envelopes, and
/// Laravel paginators; anything else is an empty list.
List<dynamic> _asList(dynamic v) {
  if (v is List) return v;
  if (v is Map) {
    final m = Map<String, dynamic>.from(v);
    for (final key in ['data', 'items']) {
      if (m[key] is List) return m[key] as List;
    }
  }
  return [];
}
