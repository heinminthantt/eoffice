import 'dart:async';
import 'dart:math' show max;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/platform_info.dart';
import '../../../../core/theme/gov_theme.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../logic/pdf_viewer_controller.dart';
import '../../logic/annotation_controller.dart';
import '../../logic/page_layout.dart';
import 'pdf_annotation_painter.dart';
import 'search_highlight_painter.dart';
import '../../../../core/pdf/pdf_engine.dart';

/// Programmatic pan that never throws when the view isn't laid out yet.
void _jumpTo(ScrollController c, double value) {
  if (!c.hasClients) return;
  c.jumpTo(value.clamp(0.0, c.position.maxScrollExtent).toDouble());
}

/// Colour-inversion filter for night reading. Applied ONLY to the
/// rendered page bitmap — annotations keep their true colours and
/// the document itself is never changed (display filter only).
const ColorFilter _nightModeFilter = ColorFilter.matrix(<double>[
  -1, 0, 0, 0, 255, //
  0, -1, 0, 0, 255, //
  0, 0, -1, 0, 255, //
  0, 0, 0, 1, 0, //
]);

class PdfPageView extends ConsumerStatefulWidget {
  final int pageNumber; // 1-based
  final bool editable;
  final ScrollController? verticalController;
  final GlobalKey? listKey;

  /// Night reading: invert the page bitmap's colours (display only).
  final bool nightMode;

  /// Fit-page display mode: cap the page width so the whole page
  /// fits inside [availableHeight] of list space.
  final bool fitPage;
  final double? availableHeight;

  /// Search hits on this page and which of them is the current one.
  final List<PdfSearchHit> searchHits;
  final int? activeHitIndex;

  const PdfPageView({
    super.key,
    required this.pageNumber,
    this.editable = true,
    this.verticalController,
    this.listKey,
    this.nightMode = false,
    this.fitPage = false,
    this.availableHeight,
    this.searchHits = const [],
    this.activeHitIndex,
  });

  @override
  ConsumerState<PdfPageView> createState() => _PdfPageViewState();
}

class _PdfPageViewState extends ConsumerState<PdfPageView> {
  ui.Image? _image;
  String? _error;
  Size _pdfSize = const Size(595, 842); // A4 fallback
  List<Offset> _current = [];
  Offset? _eraserPoint;
  // One token per eraser drag: every move event of the drag carries it,
  // so the controller folds the whole drag into a single undo command.
  Object _eraserGesture = Object();
  Offset? _textTapPoint;
  double _hOffset = 0;
  Timer? _zoomDebounce;
  int _loadGen = 0;
  double _renderedScale = 0;
  double _scaleStartZoom = 1;
  double _lastW = 0;
  double _lastViewportW = 0;
  bool _scaling = false;
  bool _isDrawing = false; // NEW: track whether the current gesture is a stroke

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _zoomDebounce?.cancel();
    super.dispose();
  }

  double _renderScaleFor(double zoom) {
    final base = PlatformInfo.pdfScaleFor(context);
    return ((base * zoom * 4).round() / 4).clamp(0.5, 2.5).toDouble();
  }

  void _onZoomChanged() {
    _zoomDebounce?.cancel();
    _zoomDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || _scaling) return;
      final zoom = ref.read(annotationControllerProvider).zoom;
      if ((_renderScaleFor(zoom) - _renderedScale).abs() > 0.01) _load();
    });
  }

  Future<void> _load() async {
    if (!mounted) return;
    final gen = ++_loadGen;
    setState(() => _error = null);
    try {
      final zoom = ref.read(annotationControllerProvider).zoom;
      final scale = _renderScaleFor(zoom);
      final ctrl = ref.read(pdfViewerControllerProvider.notifier);
      final handle = ref.read(pdfViewerControllerProvider).doc;
      if (handle == null) return;

      final size = await ctrl.engine.pageSize(handle, widget.pageNumber);
      if (!mounted || gen != _loadGen) return;
      _pdfSize = size;

      final img = await ctrl.cache.getPage(handle, widget.pageNumber, scale: scale);
      if (!mounted || gen != _loadGen) return;
      _renderedScale = scale;
      // R-7 ownership: _image is owned by PdfCacheManager (it disposes on
      // eviction/clear and on replacement in _put). This view must NOT
      // dispose it — the same image may be handed to a rebuilt view.
      setState(() => _image = img);
    } catch (e) {
      debugPrint('Page ${widget.pageNumber} render failed: $e');
      if (mounted && gen == _loadGen) setState(() => _error = e.toString());
    }
  }

  @override
  void didUpdateWidget(covariant PdfPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) _load();
  }

  void _anchorZoom(double ratio, Offset focalGlobal) {
    final v = widget.verticalController;
    if (v != null && v.hasClients) {
      final vpH = v.position.viewportDimension;
      var f = vpH / 2;
      final lb = widget.listKey?.currentContext?.findRenderObject() as RenderBox?;
      if (lb != null && lb.hasSize) {
        f = lb.globalToLocal(focalGlobal).dy.clamp(0.0, vpH).toDouble();
      }
      _jumpTo(v, (v.offset + f) * ratio - f);
    }
    if (_lastW > 0 && _lastViewportW > 0) {
      final vp = _lastViewportW;
      final w = _lastW;
      final w2 = w * ratio;
      var f = vp / 2;
      final box = context.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        f = box.globalToLocal(focalGlobal).dx.clamp(0.0, vp).toDouble();
      }
      final l = (vp - w) / 2;
      final l2 = (vp - w2) / 2;
      final c = f - l + _hOffset;
      final maxPan = max(0.0, (w2 - vp) / 2);
      setState(() => _hOffset = (l2 + c * ratio - f).clamp(-maxPan, maxPan).toDouble());
    }
  }

  Offset _toPdfPoint(Offset screen, Size widgetSize) {
    return Offset(
      screen.dx * _pdfSize.width / widgetSize.width,
      screen.dy * _pdfSize.height / widgetSize.height,
    );
  }

  /// Text tool: a tap drops a free-text note at [pdfPoint]. The note is
  /// created through the normal addStroke path, so it is undoable and
  /// saves through the v2 contract like every other type.
  Future<void> _promptTextNote(Offset pdfPoint) async {
    final l10n = AppLocalizations.of(context)!;
    final textController = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.textNoteTitle),
        content: TextField(
          controller: textController,
          autofocus: true,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(hintText: l10n.textNoteHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.cancelB),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(textController.text.trim()),
            child: Text(l10n.addB),
          ),
        ],
      ),
    );
    textController.dispose();
    if (text == null || text.isEmpty || !mounted) return;
    final ann = ref.read(annotationControllerProvider);
    ref.read(annotationControllerProvider.notifier).addStroke(
          AnnotationStroke(
            pageNumber: widget.pageNumber,
            points: [pdfPoint],
            color: ann.textColor,
            thickness: ann.textFontSize,
            type: 'text',
            text: text,
            fontSize: ann.textFontSize,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final annState = ref.watch(annotationControllerProvider);
    final pageStrokes =
        annState.strokes.where((s) => s.pageNumber == widget.pageNumber).toList();
    final zoom = annState.zoom;
    final canDraw = widget.editable && annState.tool != Tool.hand;

    if (_renderedScale > 0 &&
        (_renderScaleFor(zoom) - _renderedScale).abs() > 0.01 &&
        !(_zoomDebounce?.isActive ?? false)) {
      _onZoomChanged();
    }

    return LayoutBuilder(
      builder: (ctx, constraints) {
        // Width math lives in page_layout.dart, shared with the
        // screen's navigation offsets so the two can never disagree.
        final w = pdfEffectivePageWidth(
          _pdfSize,
          listWidth: constraints.maxWidth,
          zoom: zoom,
          fitHeightBudget: widget.fitPage ? widget.availableHeight : null,
        );
        final h = w * _pdfSize.height / _pdfSize.width;
        final widgetSize = Size(w, h);
        final viewportW = constraints.maxWidth;
        _lastW = w.toDouble();
        _lastViewportW = viewportW;

        return ClipRect(
          child: OverflowBox(
            // FIX #2: without this, OverflowBox inherits the ListView's tight
            // minWidth (= viewport) and the paper can never be narrower/wider
            // than the viewport — zoom only ever stretches the bitmap inside.
            minWidth: 0,
            maxWidth: max(viewportW, w),
            alignment: Alignment.topCenter,
            fit: OverflowBoxFit.deferToChild,
            child: Transform.translate(
              offset: Offset(
                  -_hOffset
                      .clamp(-max(0.0, (w - viewportW) / 2),
                          max(0.0, (w - viewportW) / 2))
                      .toDouble(),
                  0),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                // ponytail: border instead of blur shadow + square clip —
                // a 16-blur shadow + rounded clip per page janked scrolling.
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: context.gov.borderStrong),
                ),
                child: ClipRect(
                  child: SizedBox(
                    width: w,
                    height: h,
                    child: Stack(
                      children: [
                        if (_image != null)
                          // ponytail: isolated repaint — inking must not
                          // re-composite the multi-MB bitmap every frame.
                          RepaintBoundary(
                            child: widget.nightMode
                                ? ColorFiltered(
                                    colorFilter: _nightModeFilter,
                                    child: RawImage(
                                      image: _image,
                                      fit: BoxFit.fill,
                                      width: w,
                                      height: h,
                                    ),
                                  )
                                : RawImage(
                                    image: _image,
                                    fit: BoxFit.fill,
                                    width: w,
                                    height: h,
                                  ),
                          )
                        else if (_error != null)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.broken_image_outlined,
                                      color: Colors.grey, size: 32),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Page failed to render',
                                    style: TextStyle(
                                        color: Colors.grey, fontSize: 12),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (_error != null)
                                    Text(
                                      _error!.length > 160
                                          ? '${_error!.substring(0, 160)}…'
                                          : _error!,
                                      style: const TextStyle(
                                          color: Colors.grey, fontSize: 11),
                                      textAlign: TextAlign.center,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  TextButton(
                                    onPressed: _load,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Center(
                            child: CircularProgressIndicator(color: context.gov.accent),
                          ),

                        if (_image != null && widget.searchHits.isNotEmpty)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                size: widgetSize,
                                painter: SearchHighlightPainter(
                                  hits: widget.searchHits,
                                  activeIndex: widget.activeHitIndex,
                                  pdfSize: _pdfSize,
                                  widgetSize: widgetSize,
                                ),
                              ),
                            ),
                          ),

                        if (_image != null)
                          Positioned.fill(
                            // ponytail: isolated repaint — gesture/ink layer
                            // must not re-composite the bitmap below it.
                            child: RepaintBoundary(
                              child: GestureDetector(
                              behavior: HitTestBehavior.opaque,

                              // FIX #1: no more onPan* — scale is a superset.
                              // We branch on d.pointerCount to distinguish
                              // drawing (1 finger) from zoom/pan (2 fingers).
                              onScaleStart: (d) {
                                _scaling = true;
                                _scaleStartZoom = ref
                                    .read(annotationControllerProvider)
                                    .zoom;
                                _isDrawing = false;

                                if (canDraw && d.pointerCount == 1) {
                                  _isDrawing = true;
                                  final pt =
                                      _toPdfPoint(d.localFocalPoint, widgetSize);
                                  if (annState.tool == Tool.eraser) {
                                    _eraserGesture = Object();
                                    setState(() => _eraserPoint =
                                        d.localFocalPoint);
                                    ref
                                        .read(annotationControllerProvider
                                            .notifier)
                                        .addStroke(
                                          AnnotationStroke(
                                            pageNumber: widget.pageNumber,
                                            points: [pt],
                                            color: '#000000',
                                            thickness: 20,
                                            type: 'eraser',
                                          ),
                                          gesture: _eraserGesture,
                                        );
                                  } else if (annState.tool == Tool.line ||
                                      annState.tool == Tool.rectangle) {
                                    setState(() => _current = [pt, pt]);
                                  } else if (annState.tool == Tool.text) {
                                    _textTapPoint = pt;
                                  } else {
                                    setState(() => _current = [pt]);
                                  }
                                }
                              },

                              onScaleUpdate: (d) {
                                final notifier = ref.read(
                                    annotationControllerProvider.notifier);

                                // A second finger landed mid-stroke → abort
                                // the in-progress draw so we don't leave a
                                // half-stroke on the page.
                                if (d.pointerCount > 1 && _isDrawing) {
                                  _isDrawing = false;
                                  _textTapPoint = null;
                                  if (_current.isNotEmpty) {
                                    setState(() => _current = []);
                                  }
                                  if (_eraserPoint != null) {
                                    setState(() => _eraserPoint = null);
                                  }
                                }

                                // ── 1 finger: draw / erase / line ─────────
                                if (d.pointerCount <= 1) {
                                  if (_isDrawing && canDraw) {
                                    // Text is tap-to-place: no in-progress
                                    // stroke while the finger moves.
                                    if (annState.tool == Tool.text) return;
                                    final pt = _toPdfPoint(
                                        d.localFocalPoint, widgetSize);
                                    if (annState.tool == Tool.eraser) {
                                      setState(() => _eraserPoint =
                                          d.localFocalPoint);
                                      notifier.addStroke(
                                        AnnotationStroke(
                                          pageNumber: widget.pageNumber,
                                          points: [pt],
                                          color: '#000000',
                                          thickness: 20,
                                          type: 'eraser',
                                        ),
                                        gesture: _eraserGesture,
                                      );
                                    } else if (annState.tool == Tool.line ||
                                        annState.tool == Tool.rectangle) {
                                      if (_current.isNotEmpty) {
                                        setState(() => _current = [
                                              _current.first,
                                              pt
                                            ]);
                                      }
                                    } else {
                                      setState(() => _current.add(pt));
                                    }
                                    return;
                                  }
                                  // Hand tool (or read-only): free pan in every
                                  // direction, including diagonally. The page
                                  // drives both axes itself; the parent list
                                  // stays locked in hand mode (see
                                  // PdfViewerScreen) so nothing fights or
                                  // double-scrolls.
                                  final delta = d.focalPointDelta;
                                  if (!_isDrawing && delta != Offset.zero) {
                                    if (delta.dx != 0) {
                                      final maxPan = max(0.0, (_lastW - _lastViewportW) / 2);
                                      setState(() =>
                                          _hOffset = (_hOffset - delta.dx).clamp(-maxPan, maxPan).toDouble());
                                    }
                                    if (delta.dy != 0) {
                                      final v = widget.verticalController;
                                      if (v != null && v.hasClients) {
                                        _jumpTo(v, v.offset - delta.dy);
                                      }
                                    }
                                  }
                                  return;
                                }

                                // ── 2+ fingers: pinch zoom about the focal
                                // point, maps-style. _anchorZoom positions
                                // ABSOLUTELY from the current focal point,
                                // so it already includes finger movement —
                                // applying focalPointDelta on top of it
                                // double-counts panning and the page jumps
                                // (esp. visible on zoom-out). Never both.
                                final oldZoom = ref
                                    .read(annotationControllerProvider)
                                    .zoom;
                                final newZoom = (_scaleStartZoom * d.scale)
                                    .clamp(0.5, 2.5)
                                    .toDouble();

                                if ((newZoom - oldZoom).abs() > 0.0005) {
                                  notifier.setZoom(newZoom);
                                  _anchorZoom(
                                      newZoom / oldZoom, d.focalPoint);
                                }
                              },

                              onScaleEnd: (_) {
                                _scaling = false;

                                if (_isDrawing && canDraw) {
                                  if (annState.tool == Tool.eraser) {
                                    setState(() => _eraserPoint = null);
                                  } else if (annState.tool == Tool.text) {
                                    final tap = _textTapPoint;
                                    _textTapPoint = null;
                                    if (tap != null) _promptTextNote(tap);
                                  } else if (_current.isNotEmpty) {
                                    final tool = annState.tool;
                                    final type = tool == Tool.highlighter
                                        ? 'highlighter'
                                        : tool == Tool.line
                                            ? 'line'
                                            : tool == Tool.rectangle
                                                ? 'rectangle'
                                                : 'pen';
                                    ref
                                        .read(annotationControllerProvider
                                            .notifier)
                                        .addStroke(
                                          AnnotationStroke(
                                            pageNumber: widget.pageNumber,
                                            points: List.of(_current),
                                            color: annState.activeColor,
                                            thickness:
                                                annState.activeThickness,
                                            type: type,
                                          ),
                                        );
                                    setState(() => _current = []);
                                  }
                                }
                                _isDrawing = false;
                                _onZoomChanged();
                              },

                              child: CustomPaint(
                                size: widgetSize,
                                // ponytail: cache the full-history layer —
                                // only the active stroke repaints per frame.
                                isComplex: true,
                                willChange: true,
                                painter: PdfAnnotationPainter(
                                  strokes: pageStrokes,
                                  currentStroke: _current.isEmpty
                                      ? null
                                      : _current
                                          .map((p) => Offset(
                                                p.dx *
                                                    widgetSize.width /
                                                    _pdfSize.width,
                                                p.dy *
                                                    widgetSize.height /
                                                    _pdfSize.height,
                                              ))
                                          .toList(),
                                  currentColor: annState.activeColor,
                                  currentThickness: annState.activeThickness,
                                  isHighlighter:
                                      annState.tool == Tool.highlighter,
                                  isLine: annState.tool == Tool.line,
                                  isRectangle: annState.tool == Tool.rectangle,
                                  eraserPoint: _eraserPoint,
                                  pdfSize: _pdfSize,
                                  widgetSize: widgetSize,
                                ),
                              ),
                              ),
                            ),
                          ),

                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: context.gov.inverted.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Page ${widget.pageNumber}',
                              style: TextStyle(
                                color: context.gov.onInverted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}