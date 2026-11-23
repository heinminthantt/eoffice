import 'dart:typed_data';
import '../../../core/files/file_pick_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/gov_theme.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../documents/data/document_model.dart';
import '../../../core/pdf/pdf_cache_manager.dart';
import '../../../core/pdf/pdf_engine.dart';
import '../logic/pdf_viewer_controller.dart';
import '../logic/annotation_controller.dart';
import '../logic/page_layout.dart';
import '../logic/pdf_search_controller.dart';
import '../logic/viewer_prefs.dart';
import 'widgets/pdf_page_view.dart';
import 'widgets/annotation_toolbar.dart';
import 'widgets/page_thumbnail_strip.dart';
import 'widgets/page_scrubber.dart';
import 'widgets/outline_panel.dart';
import 'widgets/pdf_search_bar.dart';
import '../../review/data/review_repository.dart';
import '../../../core/di/providers.dart';
import '../../notifications/data/notification_provider.dart';

class PdfViewerScreen extends ConsumerStatefulWidget {
  final String publicId;
  final Uint8List? initialBytes;
  final String documentTitle;
  // False for uploader "view original/reviewed" (clean PDF — reviewed bytes
  // already have strokes burned in). True only for the admin review workspace.
  final bool showAnnotations;

  const PdfViewerScreen({
    super.key,
    required this.publicId,
    this.initialBytes,
    required this.documentTitle,
    this.showAnnotations = false,
  });

  @override
  ConsumerState<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends ConsumerState<PdfViewerScreen> {
  Uint8List? _bytes;
  DocumentModel? _docDetail;
  bool _saving = false;
  bool _readOnly = false;
  bool _reviewBegun = false;
  bool _downloadingToDevice = false;
  bool _isFullscreen = false;
  // Real per-page sizes (PDF points), loaded once on open. All page
  // navigation math uses cumulative offsets from these — never an
  // equal-page-height assumption (R-6).
  List<Size> _pageSizes = [];
  double _listWidth = 0;

  // The viewer opens in READ mode: pages scroll and zoom, but no drawing
  // tool is armed until the reviewer taps Annotate (Xodo pattern).
  bool _annotateMode = false;
  ProviderSubscription<AnnotationState>? _annSub;

  // Xodo-style navigation & reading features (Batch 10).
  bool _showThumbnails = false;
  bool _showOutline = false;
  List<PdfOutlineItem>? _outline; // null = still loading
  bool _searchOpen = false;
  PdfSearchController? _search;
  bool _nightMode = false;
  bool _fitPage = false;

  /// Height of list space available to one page, for fit-page mode:
  /// screen height minus the header and the list's own padding.
  /// Refreshed on every build.
  double _availableHeight = 0;

  /// Thumbnails get their OWN cache instance (same engine, same
  /// PdfCacheManager class) so paging through thumbnails never
  /// evicts the full-size pages being read from the shared cache.
  PdfCacheManager? _thumbCache;

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _listKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _bytes = widget.initialBytes;
    // The review workspace starts read-only: it becomes editable only when
    // the detail fetch succeeds AND shows a reviewable status. A failed
    // fetch must never leave a REVIEWED document editable (R-11).
    _readOnly = widget.showAnnotations;
    // Persist tool settings (global) and reading position (per document)
    // whenever they change while this viewer is open.
    _annSub = ref.listenManual(annotationControllerProvider, (prev, next) {
      if (prev == null) return;
      final prefs = ViewerPrefs(ref.read(secureStorageProvider));
      if (_settingsSignature(prev) != _settingsSignature(next)) {
        prefs.saveToolSettings(
          ref.read(annotationControllerProvider.notifier).toolSettingsSnapshot(),
        );
      }
      if (prev.currentPage != next.currentPage || prev.zoom != next.zoom) {
        prefs.savePosition(widget.publicId, page: next.currentPage, zoom: next.zoom);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  String _settingsSignature(AnnotationState s) =>
      '${s.tool.name}|${s.penColor}|${s.penThickness}|${s.hlColor}|${s.hlThickness}'
      '|${s.lineColor}|${s.lineThickness}|${s.shapeColor}|${s.shapeThickness}'
      '|${s.textColor}|${s.textFontSize}';

  @override
  void dispose() {
    _search?.removeListener(_onSearchChanged);
    _search?.dispose();
    _thumbCache?.clear();
    _annSub?.close();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      // First-page-fast: the PDF itself opens FIRST. The detail/review
      // GETs and the annotation fetch used to run before this and the
      // first page could not render until all of them finished; they
      // are metadata and now stream in after the document is open.
      final bytes = _bytes ?? await _downloadCurrent();
      _bytes = bytes;
      await ref.read(pdfViewerControllerProvider.notifier).openBytes(bytes);
      if (!mounted) return;

      final handle = ref.read(pdfViewerControllerProvider).doc;
      if (handle != null) {
        final engine = ref.read(pdfViewerControllerProvider.notifier).engine;
        _thumbCache = PdfCacheManager(engine: engine, maxMemoryEntries: 40);
        _search = PdfSearchController(
          totalPages: handle.pages,
          searchPage: (page, query) => engine.searchPage(handle, page, query),
        );
        // Rebuild on streamed results / current-match changes so page
        // views pick up their highlight layers.
        _search!.addListener(_onSearchChanged);
      }

      // Everything below is deferred metadata: none of it may delay
      // the first rendered page.
      await _loadMetadata();
      if (!mounted) return;
      await _loadPageSizesAndOutline();
      await _loadAnnotations();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open PDF: $e')),
        );
      }
    }
  }

  /// Document details for the metadata header + the read/review
  /// side effects of opening (moved after first paint in Batch 10).
  Future<void> _loadMetadata() async {
    try {
      final detail = await ref.read(docRepoProvider).detail(widget.publicId);
      if (mounted) {
        setState(() {
          _docDetail = detail;
          _readOnly = detail.status == 'REVIEWED';
        });
      }
      // Web parity: opening the review workspace flips SUBMITTED to
      // UNDER_REVIEW and marks the doc read server-side. That endpoint is
      // state-changing and admin-only, so fire it only for admins, and
      // only once per screen — a Retry of _open() must not re-fire it.
      final isAdmin = ref.read(roleProvider).valueOrNull == 'admin';
      if (isAdmin &&
          !_reviewBegun &&
          (detail.status == 'SUBMITTED' ||
              detail.status == 'UNDER_REVIEW')) {
        try {
          await ref
              .read(dioClientProvider)
              .get('/admin/documents/${widget.publicId}/review');
          _reviewBegun = true;
        } catch (e) {
          if (kDebugMode) debugPrint('Review-open GET failed: $e');
        }
      }
      // Both GETs above mark this document's notifications read server-side.
      // Always refresh the tab badges so they drop by one instead of going
      // stale (previously gated on roleProvider + inside try, so a slow role
      // load or a failed GET left the badge stuck).
      ref.invalidate(notifPropsProvider);
      ref.invalidate(notifProvider);
      ref.invalidate(unreadCountProvider);
    } catch (e) {
      if (kDebugMode) debugPrint('Document detail load failed: $e');
    }
  }

  Future<void> _loadPageSizesAndOutline() async {
    final viewer = ref.read(pdfViewerControllerProvider);
    final handle = viewer.doc;
    if (handle == null) return;
    final engine = ref.read(pdfViewerControllerProvider.notifier).engine;
    try {
      final sizes = <Size>[];
      for (var i = 1; i <= handle.pages; i++) {
        sizes.add(await engine.pageSize(handle, i));
      }
      if (mounted) setState(() => _pageSizes = sizes);
    } catch (e) {
      debugPrint('Page size load failed: $e');
    }
    // The reviewer's persisted tool settings and this document's last
    // reading position (page + zoom), restored once sizes are known.
    try {
      final prefs = ViewerPrefs(ref.read(secureStorageProvider));
      final settings = await prefs.readToolSettings();
      if (settings != null && mounted) {
        ref.read(annotationControllerProvider.notifier).restoreToolSettings(settings);
      }
      final pos = await prefs.readPosition(widget.publicId);
      if (pos != null && mounted) {
        ref.read(annotationControllerProvider.notifier).setZoom(pos.zoom);
        if (pos.page > 1 && pos.page <= handle.pages) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _goToPage(pos.page, handle.pages);
          });
        }
      }
    } catch (e) {
      debugPrint('Viewer state restore failed: $e');
    }
    try {
      final outline = await engine.loadOutline(handle);
      if (mounted) setState(() => _outline = outline);
    } catch (e) {
      debugPrint('Outline load failed: $e');
      // A failed outline load shows the same honest empty state as a
      // document with no bookmarks — never invented entries.
      if (mounted) setState(() => _outline = const []);
    }
  }

  Future<void> _loadAnnotations() async {
    // Review strokes only belong in the admin review workspace. The
    // uploader's "view original" must stay clean, and the flattened
    // reviewed PDF already has strokes burned in — overlaying again
    // double-draws. Clear stale strokes when not in review mode.
    //
    // Bind the annotation controller to THIS document first (R-1): if a
    // different document was open before, its unsaved strokes are reset
    // away here and can never render over or be saved against this one.
    final annController = ref.read(annotationControllerProvider.notifier);
    final switchedDocument = annController.beginDocument(widget.publicId);
    if (widget.showAnnotations) {
      try {
        final repo = ReviewRepository(ref.read(dioClientProvider));
        final anns = await repo.fetchAnnotations(widget.publicId);
        if (!mounted) return;
        // Always load this document's saved strokes after a switch.
        // Same-document re-entry with unsaved local strokes keeps them:
        // they are this document's own work, never another's.
        if (switchedDocument ||
            !ref.read(annotationControllerProvider).isDirty) {
          annController.load(anns);
        }
      } catch (e) {
        // Surface it: silently showing an empty canvas makes the admin
        // re-review blind and risks overwriting the saved review (R-2).
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Saved annotations could not be loaded: $e')),
          );
        }
      }
    } else {
      if (!mounted) return;
      annController.load(const []);
    }
  }

  Future<void> _downloadToDevice() async {
    // Real download: saves the flattened reviewed PDF to device storage via
    // the system file saver — not just on screen.
    if (_downloadingToDevice) return;
    setState(() => _downloadingToDevice = true);
    try {
      final bytes = await ref.read(docRepoProvider).downloadReviewed(widget.publicId);
      final base = _docDetail?.documentNumber ?? widget.documentTitle;
      final name = 'Reviewed_${base.replaceAll(RegExp(r'[^\w\-.]+'), '_')}.pdf';
      final uri = await FilePickService.savePdf(
        dialogTitle: 'Save reviewed PDF',
        fileName: name,
        bytes: bytes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(uri == null ? 'Save cancelled' : 'Saved to $uri')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingToDevice = false);
    }
  }

  Future<Uint8List> _downloadCurrent() async {
    final repo = ref.read(docRepoProvider);
    final raw = await repo.detailRaw(widget.publicId);
    final ver = raw['current_version'] as Map?;
    final versionId =
        ver?['id']?.toString() ?? raw['current_version_id']?.toString();
    if (versionId == null) {
      // Never guess a version id: downloading version '1' fetched the
      // wrong document's content (or a confusing 404) (R-12).
      throw Exception('This document has no downloadable version yet.');
    }
    return repo.downloadOriginal(
      widget.publicId,
      versionId,
      expectedSha256: ver?['sha256_hash'] as String?,
    );
  }

  Future<void> _save() async {
    // Re-entry guard (the button stays fully visible + tappable during
    // save; a disabled M3 button ghosts to near-invisible on dark chrome).
    if (_saving) return;
    // Defence in depth for R-1: never submit strokes bound to another
    // document, whatever path the UI took to get here.
    if (!ref
        .read(annotationControllerProvider.notifier)
        .isBoundTo(widget.publicId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Annotations belong to another document. Reopen this document and try again.')),
      );
      return;
    }
    final strokes = ref.read(annotationControllerProvider).strokes;
    if (strokes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.annotateFirst)),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = ReviewRepository(ref.read(dioClientProvider));
      await repo.submitReview(documentPublicId: widget.publicId, annotations: strokes);
      ref.read(annotationControllerProvider.notifier).markClean();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.reviewSaved)),
      );
      // The viewer is often reached via go() (inbox), where pop() throws
      // GoError('There is nothing to pop') — turning a successful save into a
      // "Save failed" message. Pop only when something is on the stack.
      final isAdmin = ref.read(roleProvider).valueOrNull == 'admin';
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(isAdmin ? '/admin/inbox' : '/documents');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Fit-page height budget, or null in fit-width mode.
  double? get _fitBudget => _fitPage ? _availableHeight : null;

  /// Cumulative scroll offsets: offsets[i] is where page i+1 starts.
  /// Built from each page's OWN size (R-6) — a short landscape page no
  /// longer shifts every later page's target. Falls back to null when
  /// sizes have not loaded or the count disagrees with the document.
  List<double>? _pageOffsets(int total, double zoom) {
    if (_pageSizes.length != total || total == 0 || _listWidth <= 0) return null;
    return pdfCumulativeOffsets(
      _pageSizes,
      listWidth: _listWidth,
      zoom: zoom,
      fitHeightBudget: _fitBudget,
    );
  }

  void _goToPage(int page, int total) {
    if (page < 1 || page > total) return;
    ref.read(annotationControllerProvider.notifier).setPage(page);
    if (_scrollController.hasClients) {
      final zoom = ref.read(annotationControllerProvider).zoom;
      final offsets = _pageOffsets(total, zoom);
      final max = _scrollController.position.maxScrollExtent;
      // Exact per-page offset when sizes are known; the old linear
      // estimate only as a fallback before sizes load.
      final target = offsets != null
          ? offsets[page - 1]
          : (page - 1) * (max / (total > 1 ? total - 1 : 1));
      _scrollController.animateTo(
        target.clamp(0.0, max).toDouble(),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  /// The indicator used to lie: currentPage only changed via the arrows,
  /// so scrolling by hand left it stuck. Sync it when scrolling settles,
  /// using the same per-page offsets the arrows use (R-6).
  void _syncPageFromScroll(int total) {
    if (!_scrollController.hasClients || total <= 1) return;
    final pos = _scrollController.position;
    if (!pos.hasContentDimensions || pos.maxScrollExtent <= 0) return;
    final zoom = ref.read(annotationControllerProvider).zoom;
    final offsets = _pageOffsets(total, zoom);
    final page = offsets != null
        ? pdfPageAtOffset(offsets, pos.pixels)
        : (((pos.pixels / pos.maxScrollExtent) * (total - 1)).round() + 1)
            .clamp(1, total);
    if (ref.read(annotationControllerProvider).currentPage != page) {
      ref.read(annotationControllerProvider.notifier).setPage(page);
    }
  }

  /// One button in the floating navigation pill (44px target).
  Widget _chromeButton({
    required IconData icon,
    required String tooltip,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final t = context.gov;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: selected ? t.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: selected ? t.accentDeep : t.ink2),
          ),
        ),
      ),
    );
  }

  /// Toggle the outline: a side panel on wide layouts, a bottom
  /// sheet on narrow ones (no room for a 280-wide panel on a phone).
  void _toggleOutline(int total) {
    if (MediaQuery.sizeOf(context).width < 700) {
      showModalBottomSheet<void>(
        context: context,
        builder: (sheetContext) => SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: OutlinePanel(
            outline: _outline,
            currentPage: ref.read(annotationControllerProvider).currentPage,
            onSelectPage: (page) {
              Navigator.of(sheetContext).pop();
              _goToPage(page, total);
            },
          ),
        ),
      );
    } else {
      setState(() {
        _showOutline = !_showOutline;
        if (_showOutline) _showThumbnails = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pdfState = ref.watch(pdfViewerControllerProvider);
    final ann = ref.watch(annotationControllerProvider);
    final total = pdfState.totalPages == 0 ? 1 : pdfState.totalPages;
    final isAdmin = ref.watch(roleProvider).valueOrNull == 'admin';
    final canAnnotate = isAdmin && !_readOnly;
    _listWidth = MediaQuery.sizeOf(context).width;
    // Read mode by default: annotation gestures arm only in annotate mode.
    final annotating = canAnnotate && _annotateMode;
    // Drawing tools claim vertical drags; if the page list stays scrollable
    // the gesture arena hands vertical strokes to the scroller instead of
    // the annotation canvas. Lock scrolling while a draw tool is active.
    // The hand tool always locks: the page pans itself on both axes (free
    // diagonal movement), and a scrollable parent would steal the vertical
    // component back — one axis each, never diagonal.
    final drawing = annotating && ann.tool != Tool.hand;
    final handPanning = annotating && ann.tool == Tool.hand;
    final listLocked = drawing || handPanning;

    // Geometry the navigation math and fit-page mode depend on. The
    // page list spans the full width; its visible height is the screen
    // minus the header (52, hidden in fullscreen) and the list's own
    // top/bottom padding (16 + 104).
    _listWidth = MediaQuery.sizeOf(context).width;
    final mq = MediaQuery.of(context);
    _availableHeight = mq.size.height -
        mq.padding.top -
        mq.padding.bottom -
        (_isFullscreen ? 0 : 52) -
        120;
    final wideLayout = _listWidth >= 700;

    final docTitle = _docDetail?.title ?? widget.documentTitle;
    final docNumber = _docDetail?.documentNumber;
    final deptName = _docDetail?.department?.name;
    final catName = _docDetail?.category?.name;
    // Phones: icon-only save, no metadata line, dot instead of the
    // unsaved pill — title + badge + labeled button never fit 360px.
    final compactHeader = MediaQuery.sizeOf(context).width < 560;

    final t = context.gov;
    return Scaffold(
      backgroundColor: t.canvas,
      body: SafeArea(
        child: Column(
          children: [
            if (!_isFullscreen)
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: t.surface,
                  border: Border(bottom: BorderSide(color: t.border)),
                ),
                child: Row(
                  children: [
                    // Flat back button
                    Material(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(6),
                      child: InkWell(
                        onTap: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(isAdmin ? '/admin/inbox' : '/documents');
                          }
                        },
                        borderRadius: BorderRadius.circular(6),
                        // 44px hit area around the unchanged 30px visual box (R-14).
                        child: SizedBox(
                          width: 44, height: 44,
                          child: Center(
                            child: Container(
                              width: 30, height: 30,
                              decoration: BoxDecoration(
                                border: Border.all(color: t.border),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Icon(Icons.chevron_left_rounded, color: t.ink2, size: 20),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Document Title & Metadata
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            docTitle,
                            style: TextStyle(
                              color: t.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (!compactHeader &&
                              (docNumber != null || deptName != null || catName != null))
                            Text(
                              [
                                if (docNumber != null) docNumber,
                                if (deptName != null) deptName,
                                if (catName != null) catName,
                              ].join(' · '),
                              style: govMonoStyle.copyWith(
                                color: t.ink3,
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),

                    // Dirty / read-only state
                    if (_readOnly)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: t.muted,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: t.border),
                        ),
                        child: Text(
                          compactHeader ? AppLocalizations.of(context)!.viewReadOnly : AppLocalizations.of(context)!.viewReviewedRO,
                          style: TextStyle(color: t.ink2, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      )
                    else if (ann.isDirty)
                      if (compactHeader)
                        Tooltip(
                          message: AppLocalizations.of(context)!.unsavedNotes,
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: CircleAvatar(radius: 4, backgroundColor: t.warning),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: t.warningSoft,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: t.warningLine),
                          ),
                          child: Text(
                            AppLocalizations.of(context)!.unsavedNotes,
                            style: TextStyle(
                              color: t.warningDeep,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                    const SizedBox(width: 8),

                    // Primary Action: Save Review, or Download reviewed PDF
                    // to device storage (system file saver).
                    if (canAnnotate)
                      if (compactHeader)
                        Tooltip(
                          message: _saving ? AppLocalizations.of(context)!.savingB : AppLocalizations.of(context)!.saveReviewB,
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: _saving
                                ? const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                                    ),
                                  )
                                : FilledButton(
                                    style: FilledButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    onPressed: _save,
                                    child: const Icon(Icons.save_outlined, size: 20),
                                  ),
                          ),
                        )
                      else
                        FilledButton.icon(
                          onPressed: _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                                )
                              : const Icon(Icons.save_outlined, size: 18),
                          label: Text(_saving ? AppLocalizations.of(context)!.savingB : AppLocalizations.of(context)!.saveReviewB),
                        )
                    else if (_readOnly)
                      OutlinedButton.icon(
                        // Always tappable: the guard inside ignores re-taps.
                        onPressed: _downloadToDevice,
                        icon: _downloadingToDevice
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2))
                            : const Icon(Icons.file_download_outlined, size: 18),
                        label: Text(_downloadingToDevice
                            ? AppLocalizations.of(context)!.savingB
                            : compactHeader
                                ? AppLocalizations.of(context)!.pdfB
                                : AppLocalizations.of(context)!.reviewedPdfB),
                      ),
                  ],
                ),
              ),

            // Viewer Area with overlays
            Expanded(
              child: Stack(
                children: [
                  // Content
                  if (pdfState.loading)
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: t.accent),
                          const SizedBox(height: 16),
                          Text(AppLocalizations.of(context)!.loadingDoc, style: TextStyle(color: t.ink2, fontSize: 13)),
                        ],
                      ),
                    )
                  else if (pdfState.error != null)
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Container(
                          margin: const EdgeInsets.all(24),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: t.surface,
                            border: Border.all(color: t.border),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: t.dangerSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(Icons.error_outline_rounded, color: t.danger, size: 24),
                              ),
                              const SizedBox(height: 14),
                              Text(AppLocalizations.of(context)!.noDoc, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: t.ink)),
                              const SizedBox(height: 6),
                              Text(pdfState.error!, style: TextStyle(color: t.ink2, fontSize: 13), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 18),
                              GovButton.primary(onPressed: _open, child: Text(AppLocalizations.of(context)!.retryB)),
                            ],
                          ),
                        ),
                      ),
                    )
                  else if (pdfState.doc == null)
                    Center(child: Text(AppLocalizations.of(context)!.noDoc, style: TextStyle(color: t.ink3)))
                  else
                    NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if (n is ScrollEndNotification) _syncPageFromScroll(total);
                        return false;
                      },
                      child: ListView.builder(
                        key: _listKey,
                        controller: _scrollController,
                        // ponytail: pre-materialize neighbors — building a
                        // 48MB page just-in-time hitched every page turn.
                        cacheExtent: 1200,
                        physics: listLocked
                            ? const NeverScrollableScrollPhysics()
                            : const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(top: 16, bottom: 104),
                        itemCount: total,
                        itemBuilder: (c, i) {
                          final page = i + 1;
                          return PdfPageView(
                            key: ValueKey(
                                '${pdfState.doc?.id ?? 'nodoc'}_$page'),
                            pageNumber: page,
                            editable: annotating,
                            verticalController: _scrollController,
                            listKey: _listKey,
                            nightMode: _nightMode,
                            fitPage: _fitPage,
                            availableHeight: _availableHeight,
                            searchHits: _search?.hitsForPage(page) ?? const [],
                            activeHitIndex: _search?.activeHitIndexOnPage(page),
                          );
                        },
                      ),
                    ),

                  // Floating page navigator — 44px hit targets, on-palette.
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: t.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(Icons.chevron_left_rounded, color: t.ink2, size: 20),
                            tooltip: AppLocalizations.of(context)!.prevPageT,
                            onPressed: ann.currentPage > 1 ? () => _goToPage(ann.currentPage - 1, total) : null,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '${ann.currentPage} / $total',
                              style: TextStyle(
                                color: t.ink,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.chevron_right_rounded, color: t.ink2, size: 20),
                            tooltip: AppLocalizations.of(context)!.nextPageT,
                            onPressed: ann.currentPage < total ? () => _goToPage(ann.currentPage + 1, total) : null,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Navigation & reading controls (Batch 10): page
                  // thumbnails, outline, text search, display options.
                  // Floating pill at top-left, mirroring the page
                  // navigator at top-right; 44px targets throughout.
                  if (!pdfState.loading && pdfState.doc != null)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: t.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _chromeButton(
                              icon: Icons.view_module_outlined,
                              tooltip: AppLocalizations.of(context)!.navThumbnails,
                              selected: _showThumbnails,
                              onTap: () => setState(() {
                                _showThumbnails = !_showThumbnails;
                                if (_showThumbnails) _showOutline = false;
                              }),
                            ),
                            _chromeButton(
                              icon: Icons.bookmark_outline_rounded,
                              tooltip: AppLocalizations.of(context)!.navOutline,
                              selected: _showOutline,
                              onTap: () => _toggleOutline(total),
                            ),
                            _chromeButton(
                              icon: Icons.search_rounded,
                              tooltip: AppLocalizations.of(context)!.navSearch,
                              selected: _searchOpen,
                              onTap: () => setState(() {
                                _searchOpen = !_searchOpen;
                                if (!_searchOpen) _search?.clear();
                              }),
                            ),
                            PopupMenuButton<String>(
                              icon: Icon(Icons.display_settings_outlined, color: t.ink2, size: 20),
                              tooltip: AppLocalizations.of(context)!.navDisplay,
                              onSelected: (v) {
                                if (v == 'fitWidth') setState(() => _fitPage = false);
                                if (v == 'fitPage') setState(() => _fitPage = true);
                                if (v == 'night') setState(() => _nightMode = !_nightMode);
                              },
                              itemBuilder: (c) => [
                                PopupMenuItem(
                                  value: 'fitWidth',
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 28,
                                        child: !_fitPage ? Icon(Icons.check_rounded, size: 18, color: t.accent) : null,
                                      ),
                                      Text(AppLocalizations.of(context)!.fitWidth),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'fitPage',
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 28,
                                        child: _fitPage ? Icon(Icons.check_rounded, size: 18, color: t.accent) : null,
                                      ),
                                      Text(AppLocalizations.of(context)!.fitPage),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'night',
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 28,
                                        child: _nightMode ? Icon(Icons.check_rounded, size: 18, color: t.accent) : null,
                                      ),
                                      Text(AppLocalizations.of(context)!.nightMode),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  enabled: false,
                                  child: Text(
                                    AppLocalizations.of(context)!.nightModeNote,
                                    style: TextStyle(color: t.ink3, fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Outline side panel (wide layouts; narrow uses a
                  // bottom sheet, see _toggleOutline).
                  if (_showOutline && wideLayout && pdfState.doc != null)
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 280,
                      child: OutlinePanel(
                        outline: _outline,
                        currentPage: ann.currentPage,
                        onSelectPage: (page) => _goToPage(page, total),
                      ),
                    ),

                  // Thumbnail strip: side on wide layouts, a bottom
                  // strip on narrow ones.
                  if (_showThumbnails && pdfState.doc != null && _thumbCache != null && wideLayout)
                    Positioned(
                      left: 0,
                      top: 64,
                      bottom: 124,
                      width: 96,
                      child: PageThumbnailStrip(
                        doc: pdfState.doc!,
                        cache: _thumbCache!,
                        totalPages: total,
                        currentPage: ann.currentPage,
                        pageSizes: _pageSizes,
                        axis: Axis.vertical,
                        onSelect: (page) => _goToPage(page, total),
                      ),
                    ),
                  if (_showThumbnails && pdfState.doc != null && _thumbCache != null && !wideLayout)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 124,
                      height: 132,
                      child: PageThumbnailStrip(
                        doc: pdfState.doc!,
                        cache: _thumbCache!,
                        totalPages: total,
                        currentPage: ann.currentPage,
                        pageSizes: _pageSizes,
                        axis: Axis.horizontal,
                        onSelect: (page) => _goToPage(page, total),
                      ),
                    ),

                  // Search bar card, under the header.
                  if (_searchOpen && _search != null)
                    Positioned(
                      top: 64,
                      left: 12,
                      right: 12,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: PdfSearchBar(
                            controller: _search!,
                            onNavigate: (m) => _goToPage(m.pageNumber, total),
                            onClose: () => setState(() {
                              _searchOpen = false;
                              _search?.clear();
                            }),
                          ),
                        ),
                      ),
                    ),

                  // Page scrubber above the annotation toolbar (the
                  // narrow thumbnail strip takes its place when open).
                  if (!pdfState.loading && pdfState.doc != null && !(_showThumbnails && !wideLayout))
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 68,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Container(
                              decoration: BoxDecoration(
                                color: t.surface,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: t.border),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: PageScrubber(
                                totalPages: total,
                                currentPage: ann.currentPage,
                                previewLoader: _thumbCache == null
                                    ? null
                                    : (p) => _thumbCache!.getPage(pdfState.doc!, p, scale: pdfThumbnailScale),
                                onJump: (page) => _goToPage(page, total),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Floating Bottom Pill Toolbar (mirroring PdfAnnotationViewer.vue:80-134)
                  if (!pdfState.loading && pdfState.doc != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 16,
                      child: Center(
                        child: AnnotationToolbar(
                          isFullscreen: _isFullscreen,
                          editable: annotating,
                          canAnnotate: canAnnotate,
                          onToggleAnnotate: canAnnotate
                              ? () => setState(() => _annotateMode = !_annotateMode)
                              : null,
                          onToggleFullscreen: () {
                            setState(() => _isFullscreen = !_isFullscreen);
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
