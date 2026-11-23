import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../data/document_model.dart';

export '../../../core/di/providers.dart' show docRepoProvider;

class DocumentListScreen extends ConsumerStatefulWidget {
  final String? initialStatus;
  const DocumentListScreen({super.key, this.initialStatus});

  @override
  ConsumerState<DocumentListScreen> createState() => _DocumentListScreenState();
}

class _DocumentListScreenState extends ConsumerState<DocumentListScreen> {
  List<DocumentModel> _docs = [];
  int _total = 0, _currentPage = 1, _lastPage = 1;
  bool _loading = true;
  String? _error;
  String _search = '', _status = '', _categoryId = '', _departmentId = '';
  List<Map<String, dynamic>> _categories = [], _departments = [];
  Timer? _debounce;
  final _searchCtrl = TextEditingController();

  bool get _isAdmin => ref.watch(roleProvider).valueOrNull == 'admin';

  List<Map<String, String>> _tabs(AppLocalizations l10n) => _isAdmin
      ? [
          {'value': '', 'label': l10n.allCats},
          {'value': 'SUBMITTED', 'label': l10n.tabSubmitted},
          {'value': 'UNDER_REVIEW', 'label': l10n.tabReview},
          {'value': 'REVIEWED', 'label': l10n.tabReviewed},
          {'value': 'TRASH', 'label': l10n.tabTrash},
        ]
      : [
          {'value': '', 'label': l10n.allCats},
          {'value': 'DRAFT', 'label': l10n.tabDrafts},
          {'value': 'SUBMITTED', 'label': l10n.tabSubmitted},
          {'value': 'UNDER_REVIEW', 'label': l10n.tabReview},
          {'value': 'REVIEWED', 'label': l10n.tabReviewed},
          {'value': 'TRASH', 'label': l10n.tabTrash},
        ];

  @override
  void initState() {
    super.initState();
    if (widget.initialStatus != null) _status = widget.initialStatus!;
    _load();
    _loadMeta();
  }

  Future<void> _loadMeta() async {
    try {
      final repo = ref.read(docRepoProvider);
      final meta = await repo.filterMeta();
      if (!mounted) return;
      setState(() {
        _categories = meta.categories;
        _departments = meta.departments;
      });
    } catch (e) {
      if (kDebugMode) debugPrint('Document list meta load failed: $e');
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(docRepoProvider);
      final p = await repo.listPaginated(
        search: _search,
        status: _status,
        categoryId: _categoryId,
        departmentId: _departmentId,
        page: _currentPage,
      );
      if (!mounted) return;
      setState(() {
        _docs = p.data;
        _total = p.total;
        _currentPage = p.currentPage;
        _lastPage = p.lastPage;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setStatus(String v) {
    setState(() {
      _status = v;
      _currentPage = 1;
    });
    _load();
  }

  void _apply() {
    setState(() => _currentPage = 1);
    _load();
  }

  void _debouncedApply() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _apply);
  }

  void _reset() {
    _searchCtrl.clear();
    setState(() {
      _search = '';
      _status = '';
      _categoryId = '';
      _departmentId = '';
      _currentPage = 1;
    });
    _load();
  }

  Future<void> _askRestore(DocumentModel d) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.restoreT),
        content: Text(l10n.restoreM(d.title)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelB)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.restoreB)),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(docRepoProvider).restore(d.publicId);
      _load();
    }
  }

  Future<void> _askDeleteForever(DocumentModel d) async {
    final l10n = AppLocalizations.of(context)!;
    final gov = context.gov;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteT),
        content: Text(l10n.deleteM(d.title)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelB)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gov.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.deleteForever),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(docRepoProvider).forceDelete(d.publicId);
      _load();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    final hasActiveFilters =
        _search.isNotEmpty || _status.isNotEmpty || _categoryId.isNotEmpty || _departmentId.isNotEmpty;
    final isTrash = _status == 'TRASH';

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
                  title: _isAdmin ? 'All Documents' : 'My Documents',
                  subtitle: 'Find, open, and track every document.',
                  action: _isAdmin
                      ? null
                      : FilledButton.icon(
                          onPressed: () => context.go('/documents/create'),
                          icon: const Icon(Icons.add_rounded, size: 19),
                          label: Text(AppLocalizations.of(context)!.newB),
                        ),
                ),
                const SizedBox(height: 14),
                // Status quick-filters: big, thumb-friendly pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _tabs(l10n).map((tab) {
                      final active = _status == tab['value'];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(tab['label']!),
                          selected: active,
                          onSelected: (_) => _setStatus(tab['value']!),
                          showCheckmark: false,
                          selectedColor: t.inverted,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: active ? t.onInverted : t.ink2,
                          ),
                          side: BorderSide(color: active ? t.inverted : t.border),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                // Search + filters in one card
                GovCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      GovSearchField(
                        controller: _searchCtrl,
                        hint: 'Search title or document number…',
                        onChanged: (v) {
                          _search = v;
                          _debouncedApply();
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('cat:$_categoryId:${_categories.length}'),
                              initialValue: _categoryId.isEmpty ? '' : _categoryId,
                              decoration: InputDecoration(
                                labelText: AppLocalizations.of(context)!.catF,
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                              items: [
                                DropdownMenuItem(value: '', child: Text(AppLocalizations.of(context)!.allCats, style: TextStyle(fontSize: 14))),
                                ..._categories.map((c) => DropdownMenuItem(
                                    value: govMetaId(c),
                                    child: Text(govMetaName(c), style: const TextStyle(fontSize: 14)))),
                              ],
                              onChanged: (v) {
                                setState(() => _categoryId = v ?? '');
                                _apply();
                              },
                            ),
                          ),
                          if (_isAdmin) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                key: ValueKey('dept:$_departmentId:${_departments.length}'),
                                initialValue: _departmentId.isEmpty ? '' : _departmentId,
                                decoration: InputDecoration(
                                  labelText: AppLocalizations.of(context)!.deptF,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                ),
                                items: [
                                  DropdownMenuItem(value: '', child: Text(AppLocalizations.of(context)!.allDepts, style: TextStyle(fontSize: 14))),
                                  ..._departments.map((d) => DropdownMenuItem(
                                      value: govMetaId(d),
                                      child: Text(govMetaName(d), style: const TextStyle(fontSize: 14)))),
                                ],
                                onChanged: (v) {
                                  setState(() => _departmentId = v ?? '');
                                  _apply();
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (hasActiveFilters)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _reset,
                            icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
                            label: Text(AppLocalizations.of(context)!.resetF),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(l10n.foundN(_total),
                          style: TextStyle(fontSize: 12.5, color: t.ink2, fontWeight: FontWeight.w500)),
                    ),
                    if (_loading)
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2)),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),

          if (_error != null)
            SliverToBoxAdapter(child: GovErrorView(message: _error!, onRetry: _load))
          else if (_loading && _docs.isEmpty)
            const SliverToBoxAdapter(child: GovListSkeleton(rows: 6))
          else if (_docs.isEmpty)
            SliverToBoxAdapter(
              child: GovEmptyState(
                icon: isTrash ? Icons.delete_outline_rounded : Icons.search_off_rounded,
                title: isTrash ? 'Trash is empty' : 'No documents found',
                subtitle: isTrash ? 'Deleted documents will appear here.' : 'Try a different search or clear the filters.',
                actionLabel: hasActiveFilters ? 'Clear filters' : null,
                onAction: hasActiveFilters ? _reset : null,
              ),
            )
          else if (MediaQuery.sizeOf(context).width >= GovBreakpoints.mediumMax)
            // Desktop: YouTrack-style dense table instead of cards, built as
            // a header sliver + lazy row slivers (was one eager Column).
            ..._docTableSlivers(isTrash)
          else
            // Lazy list: only visible rows are built = smooth on big inboxes.
            // No itemExtent: GovDocTile height varies with text scaling and
            // the trash variant's trailing actions, so a fixed extent would
            // clip or overlap rows.
            SliverList.builder(
              itemCount: _docs.length,
              itemBuilder: (context, i) {
                final doc = _docs[i];
                if (isTrash) {
                  return GovDocTile(
                    title: doc.title,
                    documentNumber: doc.documentNumber,
                    meta: '${l10n.inTrashV} · v${doc.versionNumber ?? 1}',
                    status: doc.status,
                    onTap: () => context.go('/documents/${doc.publicId}'),
                    trailingAction: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(onPressed: () => _askRestore(doc), child: Text(AppLocalizations.of(context)!.restoreB)),
                        if (_isAdmin)
                          TextButton(
                            onPressed: () => _askDeleteForever(doc),
                            style: TextButton.styleFrom(foregroundColor: t.danger),
                            child: Text(AppLocalizations.of(context)!.deleteB),
                          ),
                      ],
                    ),
                  );
                }
                final meta = [
                  if (doc.departmentName.isNotEmpty) doc.departmentName,
                  doc.categoryName,
                  'v${doc.versionNumber ?? 1}',
                  if (doc.submittedAt != null) doc.formattedSubmittedAt,
                ].join(' · ');
                return RepaintBoundary(
                  child: GovDocTile(
                    title: doc.title,
                    documentNumber: doc.documentNumber,
                    meta: meta,
                    status: doc.status,
                    onTap: () => context.go('/documents/${doc.publicId}'),
                  ),
                );
              },
            ),

          if (_lastPage > 1)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: GovPagination(
                  page: _currentPage,
                  lastPage: _lastPage,
                  total: _total,
                  onPrev: _currentPage > 1
                      ? () {
                          setState(() => _currentPage--);
                          _load();
                        }
                      : null,
                  onNext: _currentPage < _lastPage
                      ? () {
                          setState(() => _currentPage++);
                          _load();
                        }
                      : null,
                  onJump: (p) {
                    setState(() => _currentPage = p);
                    _load();
                  },
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
        ),
      ),
    );
  }

  /// Dense issue table for desktop: ID · Title · Department · State ·
  /// Updated, click a row to open. Trash adds an actions column.
  /// Header and rows are separate slivers so rows build lazily; the card
  /// border is split across them (top+sides on the header, sides on rows,
  /// bottom on the last row) to keep the old single-container look.
  List<Widget> _docTableSlivers(bool isTrash) {
    return [
      SliverToBoxAdapter(child: _docTableHeader(isTrash)),
      SliverList.builder(
        itemCount: _docs.length,
        itemBuilder: (context, i) =>
            _docTableRow(_docs[i], isTrash, i == _docs.length - 1),
      ),
    ];
  }

  Widget _docTableHeader(bool isTrash) {
    final t = context.gov;
    final headerStyle = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.7, color: t.ink3);
    return Container(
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
            Expanded(flex: 5, child: Text(AppLocalizations.of(context)!.titleH, style: headerStyle)),
            Expanded(flex: 2, child: Text(AppLocalizations.of(context)!.deptH, style: headerStyle)),
            Expanded(flex: 2, child: Text(AppLocalizations.of(context)!.stateH, style: headerStyle)),
            SizedBox(width: 100, child: Text(AppLocalizations.of(context)!.updatedH, style: headerStyle, textAlign: TextAlign.right)),
            if (isTrash) const SizedBox(width: 150),
            const SizedBox(width: 36),
          ],
        ),
      ),
    );
  }

  Widget _docTableRow(DocumentModel doc, bool isTrash, bool last) {
    final t = context.gov;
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
        child: _docRow(doc, isTrash, last),
      ),
    );
  }

  Widget _docRow(DocumentModel doc, bool isTrash, bool last) {
    final t = context.gov;
    return Container(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: t.border)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.go('/documents/${doc.publicId}'),
          hoverColor: t.rowHover,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 150,
                  child: Text(
                    doc.documentNumber,
                    style: govMonoStyle.copyWith(fontSize: 12, color: t.accentDeep),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Text(doc.title,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: t.ink),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  flex: 2,
                  child: Text(doc.departmentName,
                      style: TextStyle(fontSize: 12.5, color: t.ink2),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  flex: 2,
                  child: Align(alignment: Alignment.centerLeft, child: GovStatusBadge(status: doc.status)),
                ),
                SizedBox(
                  width: 100,
                  child: Text(doc.submittedAt != null ? doc.formattedSubmittedAt : '',
                      style: TextStyle(fontSize: 12, color: t.ink2), textAlign: TextAlign.right),
                ),
                if (isTrash)
                  SizedBox(
                    width: 150,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(onPressed: () => _askRestore(doc), child: Text(AppLocalizations.of(context)!.restoreB)),
                        if (_isAdmin)
                          TextButton(
                            onPressed: () => _askDeleteForever(doc),
                            style: TextButton.styleFrom(foregroundColor: t.danger),
                            child: Text(AppLocalizations.of(context)!.deleteB),
                          ),
                      ],
                    ),
                  ),
                SizedBox(
                  width: 36,
                  child: Icon(Icons.chevron_right_rounded, color: t.ink3, size: 18),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
