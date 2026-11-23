import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../notifications/data/notification_provider.dart';

class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  String? _error;
  String _view = 'action', _category = '', _department = '';
  String _query = '';
  int _page = 1;
  static const int _perPage = 10;
  Timer? _debounce;

  // Memoised data-shaping (V-7): flattening the whole inbox and filtering it
  // used to run inside build() on every rebuild. The flat list is rebuilt
  // only when _data identity changes; the filtered list only when the query
  // (or the flat list) changes.
  Map<String, dynamic>? _flatSource;
  List<MapEntry<String, Map<String, dynamic>>> _flat = [];
  String? _visibleQuery;
  List<MapEntry<String, Map<String, dynamic>>> _visible = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(adminRepoProvider);
      final d = await repo.inbox(view: _view, category: _category, department: _department);
      if (!mounted) return;
      setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setView(String v) {
    if (_view == v) return;
    setState(() {
      _view = v;
      _page = 1;
    });
    _load();
  }

  void _setCategory(String c) {
    setState(() {
      _category = c;
      _page = 1;
    });
    _load();
  }

  void _setDept(String d) {
    setState(() {
      _department = d;
      _page = 1;
    });
    _load();
  }

  void _setQuery(String q) {
    setState(() {
      _query = q;
      _page = 1;
    });
  }

  // 350ms debounce, matching the document list: previously every keystroke
  // triggered a whole-page setState and a full re-filter.
  void _onQueryChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _setQuery(q));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _markAllRead() async {
    await ref.read(adminRepoProvider).markAllNotificationsRead();
    ref.invalidate(notifPropsProvider);
    ref.invalidate(unreadCountProvider);
    _load();
  }

  Future<void> _askTrash(Map<String, dynamic> doc) async {
    final gov = context.gov;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.trashAskT),
        content: Text(
            AppLocalizations.of(context)!.trashAskM((doc['title'] ?? '').toString())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppLocalizations.of(context)!.cancelB)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gov.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context)!.trashB),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(adminRepoProvider).trashDoc(doc['public_id'] as String);
      _load();
    }
  }

  String _formatDate(dynamic d) {
    if (d == null) return '-';
    try {
      final dt = DateTime.parse(d.toString()).toLocal();
      return DateFormat('MMM d, y').format(dt);
    } catch (_) {
      return d.toString().split('T').first;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final grouped = govAsMap(_data['groupedDocuments']);
    final categories = govMetaList(_data['categories']);
    final departments = govMetaList(_data['departments']);
    final counts = govAsMap(_data['counts']);
    final viewCounts = govAsMap(_data['viewCounts']);
    final unread = (_data['unreadNotificationsCount'] as num?)?.toInt() ?? 0;

    final catCounts = govAsMap(counts['categories']);
    final deptCounts = govAsMap(counts['departments']);
    final totalCatCount = catCounts.values.fold<int>(0, (s, n) => s + ((n as num?)?.toInt() ?? 0));
    final totalDeptCount = deptCounts.values.fold<int>(0, (s, n) => s + ((n as num?)?.toInt() ?? 0));

    // Client-side pagination over the flattened groups (backend returns the
    // whole filtered inbox at once). Slice first, then regroup so headers
    // still render per page. Flatten + filter are memoised (see state).
    if (!identical(_flatSource, _data)) {
      _flatSource = _data;
      _flat = <MapEntry<String, Map<String, dynamic>>>[
        for (final e in grouped.entries)
          for (final d in govAsList(e.value).whereType<Map>().map((m) => Map<String, dynamic>.from(m)))
            MapEntry(e.key, d),
      ];
      _visibleQuery = null;
    }
    if (_visibleQuery != _query) {
      _visibleQuery = _query;
      // YouTrack-style instant search: title, document number, department.
      final q = _query.trim().toLowerCase();
      _visible = q.isEmpty
          ? _flat
          : _flat.where((e) {
              final d = e.value;
              final dept = d['department'];
              final hay = '${d['title'] ?? ''} ${d['document_number'] ?? ''} ${dept is Map ? dept['name'] ?? '' : ''}'.toLowerCase();
              return hay.contains(q);
            }).toList();
    }
    final visible = _visible;
    final totalVisible = visible.length;
    final lastPage = (totalVisible / _perPage).ceil().clamp(1, 1 << 30);
    final page = _page.clamp(1, lastPage);
    final start = (page - 1) * _perPage;
    final pageItems = visible.sublist(start, (start + _perPage).clamp(0, visible.length));
    final pageGrouped = <String, List<Map<String, dynamic>>>{};
    for (final item in pageItems) {
      pageGrouped.putIfAbsent(item.key, () => []).add(item.value);
    }

    final isWide = MediaQuery.sizeOf(context).width >= GovBreakpoints.mediumMax;

    return ColoredBox(
      color: t.canvas,
      child: RefreshIndicator(
        color: t.accent,
        onRefresh: _load,
        child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GovPageHeader(
                  title: 'Inbox',
                  subtitle: AppLocalizations.of(context)!.docsWaiting(totalVisible),
                  action: unread > 0
                      ? TextButton.icon(
                          onPressed: _markAllRead,
                          icon: const Icon(Icons.mark_email_read_outlined, size: 18),
                          label: Text(AppLocalizations.of(context)!.markAllReadN(unread)),
                        )
                      : null,
                ),
                const SizedBox(height: 14),
                // One clear switch instead of custom pills
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'action',
                      icon: const Icon(Icons.pending_actions_outlined, size: 18),
                      label: Text(AppLocalizations.of(context)!.needActionN((viewCounts['action'] as num?)?.toInt() ?? 0)),
                    ),
                    ButtonSegment(
                      value: 'archive',
                      icon: const Icon(Icons.archive_outlined, size: 18),
                      label: Text(AppLocalizations.of(context)!.archiveN((viewCounts['archive'] as num?)?.toInt() ?? 0)),
                    ),
                  ],
                  selected: {_view},
                  onSelectionChanged: (s) => _setView(s.first),
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: t.inverted,
                    selectedForegroundColor: t.onInverted,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  ),
                ),
                const SizedBox(height: 14),
                // YouTrack-style query bar: instant search over the loaded inbox.
                GovSearchField(
                  hint: 'Search ID, title, department…',
                  onChanged: _onQueryChanged,
                ),
                const SizedBox(height: 12),
                if (isWide) ...[
                  // Desktop: one compact filter row instead of chip rails.
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _category,
                          decoration: const InputDecoration(
                            hintText: 'Category',
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          items: [
                            DropdownMenuItem(value: '', child: Text(AppLocalizations.of(context)!.allCatsN(totalCatCount))),
                            ...categories.map((c) {
                              final code = govMetaId(c);
                              final count = (catCounts[code] as num?)?.toInt() ?? 0;
                              return DropdownMenuItem(value: code, child: Text('${govMetaName(c)} ($count)'));
                            }),
                          ],
                          onChanged: (v) => _setCategory(v ?? ''),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _department,
                          decoration: const InputDecoration(
                            hintText: 'Department',
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          items: [
                            DropdownMenuItem(value: '', child: Text(AppLocalizations.of(context)!.allDeptsN(totalDeptCount))),
                            ...departments.map((d) {
                              final code = govMetaId(d);
                              final count = (deptCounts[code] as num?)?.toInt() ?? 0;
                              return DropdownMenuItem(value: code, child: Text('${govMetaName(d)} ($count)'));
                            }),
                          ],
                          onChanged: (v) => _setDept(v ?? ''),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ] else ...[
                // Category filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip(AppLocalizations.of(context)!.allCats, totalCatCount, _category == '', () => _setCategory('')),
                      ...categories.map((c) {
                        final code = govMetaId(c);
                        final name = govMetaName(c);
                        final count = (catCounts[code] as num?)?.toInt() ?? 0;
                        return _filterChip(name, count, _category == code, () => _setCategory(code));
                      }),
                    ],
                  ),
                ),
                // Department filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip(AppLocalizations.of(context)!.allDepts, totalDeptCount, _department == '', () => _setDept(''), small: true),
                      ...departments.map((d) {
                        final code = govMetaId(d);
                        final name = govMetaName(d);
                        final count = (deptCounts[code] as num?)?.toInt() ?? 0;
                        return _filterChip(name, count, _department == code, () => _setDept(code), small: true);
                      }),
                    ],
                  ),
                ),
                ],
                const SizedBox(height: 14),
                if (_loading && grouped.isEmpty)
                  const GovListSkeleton(rows: 5)
                else if (_error != null)
                  GovErrorView(message: _error!, onRetry: _load)
                else if (grouped.isEmpty)
                  GovEmptyState(
                    icon: Icons.inbox_outlined,
                    title: AppLocalizations.of(context)!.caughtUp,
                    subtitle: AppLocalizations.of(context)!.noMatch,
                  ),
              ],
            ),
          ),

          if (!_loading && _error == null)
            if (isWide)
              ..._ytTableSlivers(pageItems)
            else
              for (final entry in pageGrouped.entries) ..._groupSlivers(entry.key, entry.value),

          if (!_loading && _error == null && lastPage > 1)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: GovPagination(
                  page: page,
                  lastPage: lastPage,
                  total: totalVisible,
                  onPrev: page > 1 ? () => setState(() => _page = page - 1) : null,
                  onNext: page < lastPage ? () => setState(() => _page = page + 1) : null,
                  onJump: (p) => setState(() => _page = p),
                ),
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
        ),
      ),
    );
  }

  /// YouTrack issue list: one dense table (ID · Summary · Department ·
  /// State · Submitted), instant search above, click a row to review.
  /// Header and rows are separate slivers so rows build lazily; the card
  /// border is split across them like the document table's.
  List<Widget> _ytTableSlivers(List<MapEntry<String, Map<String, dynamic>>> items) {
    final t = context.gov;
    final headerStyle = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.7, color: t.ink3);
    return [
      SliverToBoxAdapter(
        child: Container(
          decoration: BoxDecoration(
            color: t.surface,
            border: Border(
              top: BorderSide(color: t.border),
              left: BorderSide(color: t.border),
              right: BorderSide(color: t.border),
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          ),
          clipBehavior: Clip.hardEdge,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.border))),
            child: Row(
              children: [
                SizedBox(width: 150, child: Text(AppLocalizations.of(context)!.idH, style: headerStyle)),
                Expanded(flex: 5, child: Text(AppLocalizations.of(context)!.summaryH, style: headerStyle)),
                Expanded(flex: 2, child: Text(AppLocalizations.of(context)!.deptH, style: headerStyle)),
                Expanded(flex: 2, child: Text(AppLocalizations.of(context)!.stateH, style: headerStyle)),
                SizedBox(width: 110, child: Text(AppLocalizations.of(context)!.submittedH, style: headerStyle, textAlign: TextAlign.right)),
                SizedBox(width: 40),
              ],
            ),
          ),
        ),
      ),
      if (items.isEmpty)
        SliverToBoxAdapter(
          child: Container(
            decoration: BoxDecoration(
              color: t.surface,
              border: Border(
                left: BorderSide(color: t.border),
                right: BorderSide(color: t.border),
                bottom: BorderSide(color: t.border),
              ),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text('No issues match. New submissions land here.', style: TextStyle(color: t.ink2, fontSize: 13)),
              ),
            ),
          ),
        )
      else
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, i) {
            final last = i == items.length - 1;
            return Container(
              decoration: BoxDecoration(
                color: t.surface,
                border: Border(
                  left: BorderSide(color: t.border),
                  right: BorderSide(color: t.border),
                  bottom: last ? BorderSide(color: t.border) : BorderSide.none,
                ),
              ),
              child: ClipRRect(
                borderRadius: last
                    ? const BorderRadius.vertical(bottom: Radius.circular(8))
                    : BorderRadius.zero,
                child: _ytRow(items[i].value, last),
              ),
            );
          },
        ),
    ];
  }

  Widget _ytRow(Map<String, dynamic> doc, bool last) {
    final t = context.gov;
    final isUnread = doc['read_by_me'] == false && doc['status'] == 'SUBMITTED';
    final dept = doc['department'];
    return Container(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: t.border)),
        color: isUnread ? t.accentSoft : Colors.transparent,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.go('/admin/documents/${doc['public_id']}/review'),
          hoverColor: t.rowHover,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 150,
                  child: Row(
                    children: [
                      Container(
                        width: 8, height: 8,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isUnread ? t.accent : Colors.transparent,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          (doc['document_number'] ?? '').toString(),
                          style: govMonoStyle.copyWith(fontSize: 12, color: t.accentDeep),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Text(
                    (doc['title'] ?? 'Untitled').toString(),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
                      color: t.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    dept is Map ? (dept['name'] ?? '').toString() : '',
                    style: TextStyle(fontSize: 12.5, color: t.ink2),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: GovStatusBadge(status: (doc['status'] ?? '').toString(), isNew: isUnread),
                  ),
                ),
                SizedBox(
                  width: 110,
                  child: Text(
                    _formatDate(doc['submitted_at']),
                    style: TextStyle(fontSize: 12, color: t.ink2),
                    textAlign: TextAlign.right,
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Icon(Icons.chevron_right_rounded, color: t.ink3, size: 18),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _groupSlivers(String catName, List<Map<String, dynamic>> docs) {
    if (docs.isEmpty) return [];
    final t = context.gov;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 10),
          child: GovSectionLabel('$catName · ${docs.length}'),
        ),
      ),
      SliverList.builder(
        itemCount: docs.length,
        itemBuilder: (context, i) {
          final doc = docs[i];
          final isSubmitted = doc['status'] == 'SUBMITTED';
          final isUnread = doc['read_by_me'] == false;
          final isNew = isSubmitted && isUnread;
          final dept = doc['department'];
          final meta = [
            if (dept is Map && dept['name'] != null) dept['name'].toString(),
            (doc['document_number'] ?? '').toString(),
            if (doc['submitted_at'] != null) _formatDate(doc['submitted_at']),
          ].where((e) => e.isNotEmpty).join(' · ');
          return RepaintBoundary(
            child: GovDocTile(
              title: (doc['title'] ?? 'Untitled').toString(),
              documentNumber: (doc['document_number'] ?? '').toString(),
              meta: meta,
              status: (doc['status'] ?? '').toString(),
              isNew: isNew,
              onTap: () => context.go('/admin/documents/${doc['public_id']}/review'),
              trailingAction: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(minimumSize: const Size(48, 40), padding: const EdgeInsets.symmetric(horizontal: 12)),
                    onPressed: () => context.go('/admin/documents/${doc['public_id']}/review'),
                    child: Text(doc['status'] == 'REVIEWED' ? 'View' : 'Review'),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded, size: 19, color: t.ink3),
                    tooltip: 'Move to trash',
                    onPressed: () => _askTrash(doc),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ];
  }

  Widget _filterChip(String label, int count, bool active, VoidCallback onTap, {bool small = false}) {
    final t = context.gov;
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: FilterChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: active ? t.onInverted.withValues(alpha: 0.18) : t.muted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('$count',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: active ? t.onInverted : t.ink2)),
            ),
          ],
        ),
        selected: active,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: t.inverted,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: active ? t.onInverted : t.ink2,
        ),
        side: BorderSide(color: active ? t.inverted : t.border),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: small ? 4 : 6),
      ),
    );
  }

}
