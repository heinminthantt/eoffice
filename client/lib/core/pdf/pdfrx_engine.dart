import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart' as pdfrx;
import 'pdf_engine.dart';
import 'isolate_pdf_processor.dart';

class PdfrxEngine implements PdfEngine {
  final Map<String, pdfrx.PdfDocument> _open = {};
  int _idSeq = 0;
  bool _initialized = false;

  void _ensureInit() {
    if (_initialized) return;
    try {
      pdfrx.pdfrxFlutterInitialize();
    } catch (e) {
      // Keep going: the first real engine call surfaces the failure.
      if (kDebugMode) debugPrint('pdfrx initialisation failed: $e');
    }
    _initialized = true;
  }

  @override
  Future<PdfDocumentHandle> open(Uint8List bytes, {String? password, String? sourceName}) async {
    _ensureInit();

    final isHeaderValid = await IsolatePdfProcessor.validatePdfHeaderInIsolate(bytes);
    if (!isHeaderValid) {
      throw PdfEngineException('Invalid PDF header — missing %PDF-', code: 'bad_header');
    }
    if (bytes.length > 50 * 1024 * 1024) {
      throw PdfEngineException('PDF exceeds 50 MB limit', code: 'too_large');
    }

    try {
      final doc = await pdfrx.PdfDocument.openData(
        bytes,
        passwordProvider: password != null ? pdfrx.createSimplePasswordProvider(password) : null,
        sourceName: sourceName ?? 'mem_${DateTime.now().microsecondsSinceEpoch}.pdf',
        maxSizeToCacheOnMemory: 1 * 1024 * 1024,
      );
      final id = 'doc_${_idSeq++}_${DateTime.now().microsecondsSinceEpoch}';
      _open[id] = doc;
      final pageCount = doc.pages.length;
      if (pageCount == 0) {
        await doc.dispose();
        throw PdfEngineException('PDF has no pages', code: 'empty');
      }
      return PdfDocumentHandle(id, pageCount, sourceName: sourceName);
    } on pdfrx.PdfPasswordException {
      throw PdfEngineException('Password required or incorrect', code: 'password_required');
    } catch (e) {
      if (e is PdfEngineException) rethrow;
      throw PdfEngineException('Failed to open PDF: $e', code: 'open_failed');
    }
  }

  @override
  int pageCount(PdfDocumentHandle doc) => doc.pages;

  @override
  Future<ui.Size> pageSize(PdfDocumentHandle handle, int pageNumber) async {
    final doc = _open[handle.id];
    if (doc == null) throw PdfEngineException('Document closed', code: 'closed');
    if (pageNumber < 1 || pageNumber > doc.pages.length) throw PdfEngineException('Page $pageNumber out of range', code: 'range');
    var page = doc.pages[pageNumber - 1];
    if ((page.width <= 0 || page.height <= 0) && !page.isLoaded) {
      final loaded = await page.waitForLoaded(timeout: const Duration(seconds: 5));
      if (loaded != null) page = loaded;
    }
    if (page.width <= 0 || page.height <= 0) {
      return const ui.Size(595, 842);
    }
    return ui.Size(page.width, page.height);
  }

  @override
  Future<ui.Image> renderPage(PdfDocumentHandle handle, int pageNumber, {double scale = 2.0}) async {
    final doc = _open[handle.id];
    if (doc == null) throw PdfEngineException('Document closed', code: 'closed');
    if (pageNumber < 1 || pageNumber > doc.pages.length) {
      throw PdfEngineException('Page $pageNumber out of range', code: 'range');
    }

    final clamped = scale.clamp(0.5, 2.5).toDouble();
    var page = doc.pages[pageNumber - 1];
    // Progressive/large docs may report pages before dimensions are known;
    // rendering too early yields blank/white output or null.
    if (!page.isLoaded) {
      final loaded = await page.waitForLoaded(timeout: const Duration(seconds: 5));
      if (loaded != null) page = loaded;
    }
    // ponytail: 3072px cap — 4096px pages (~64MB textures) janked
    // scroll on all devices for no visible sharpness gain.
    final w = (page.width * clamped).toInt().clamp(32, 3072).toInt();
    final h = (page.height * clamped).toInt().clamp(32, 3072).toInt();

    pdfrx.PdfImage? pdfImage;
    try {
      // width/height alone only crop a sub-area rendered at 72dpi (mostly
      // white canvas); fullWidth/fullHeight scale the page into the bitmap.
      pdfImage = await page.render(
        width: w,
        height: h,
        fullWidth: w.toDouble(),
        fullHeight: h.toDouble(),
        backgroundColor: 0xFFFFFFFF,
      );
    } catch (e) {
      throw PdfEngineException('Render failed page $pageNumber: $e', code: 'render_failed');
    }

    if (pdfImage == null) throw PdfEngineException('Render returned null page $pageNumber', code: 'render_null');

    try {
      return await _pdfImageToUiImage(pdfImage);
    } finally {
      try { pdfImage.dispose(); } catch (e) { if (kDebugMode) debugPrint('PdfImage dispose failed: $e'); }
    }
  }

  Future<ui.Image> _pdfImageToUiImage(pdfrx.PdfImage pdfImg) async {
    final bgra = pdfImg.pixels;
    if (bgra.length != pdfImg.width * pdfImg.height * 4) {
      throw PdfEngineException('Pixel buffer size mismatch', code: 'pixel_mismatch');
    }
    // ponytail: decode BGRA in place — the old BGRA→RGBA copy via compute
    // doubled every page-open for zero visual difference.
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(bgra, pdfImg.width, pdfImg.height, ui.PixelFormat.bgra8888, completer.complete);
    return completer.future;
  }

  @override
  Future<List<PdfOutlineItem>> loadOutline(PdfDocumentHandle handle) async {
    final doc = _open[handle.id];
    if (doc == null) throw PdfEngineException('Document closed', code: 'closed');
    // pdfrx 2.6.1: PdfDocument.loadOutline() -> List<PdfOutlineNode>,
    // node.dest is a PdfDest with a 1-based pageNumber (or null).
    final nodes = await doc.loadOutline();
    PdfOutlineItem convert(pdfrx.PdfOutlineNode n) {
      final p = n.dest?.pageNumber;
      return PdfOutlineItem(
        title: n.title,
        pageNumber: (p != null && p >= 1 && p <= doc.pages.length) ? p : null,
        children: n.children.map(convert).toList(),
      );
    }

    return nodes.map(convert).toList();
  }

  @override
  Future<List<PdfSearchHit>> searchPage(PdfDocumentHandle handle, int pageNumber, String query) async {
    final doc = _open[handle.id];
    if (doc == null) throw PdfEngineException('Document closed', code: 'closed');
    if (pageNumber < 1 || pageNumber > doc.pages.length) {
      throw PdfEngineException('Page $pageNumber out of range', code: 'range');
    }
    if (query.isEmpty) return const [];
    var page = doc.pages[pageNumber - 1];
    if (!page.isLoaded) {
      final loaded = await page.waitForLoaded(timeout: const Duration(seconds: 5));
      if (loaded != null) page = loaded;
    }
    // pdfrx 2.6.1: PdfPage.loadStructuredText() (extension) builds the
    // fragment model; PdfPageText.allMatches streams PdfPageTextRange
    // hits whose fragment bounding rects are in PDF coordinates
    // (bottom-left origin, y up). Convert to top-left origin here.
    final text = await page.loadStructuredText();
    if (text.fullText.isEmpty) return const [];
    final ranges = await text.allMatches(query, caseInsensitive: true).toList();
    var pageHeight = page.height;
    if (pageHeight <= 0) {
      // Dimensions not reported yet — use pageSize()'s own fallback
      // chain rather than converting rects against a zero height.
      pageHeight = (await pageSize(handle, pageNumber)).height;
    }
    ui.Rect convert(pdfrx.PdfRect r) =>
        ui.Rect.fromLTRB(r.left, pageHeight - r.top, r.right, pageHeight - r.bottom);
    return ranges.map((range) {
      var rects = range
          .enumerateFragmentBoundingRects()
          .map((f) => convert(f.bounds))
          .where((r) => !r.isEmpty)
          .toList();
      if (rects.isEmpty) {
        final b = convert(range.bounds);
        if (!b.isEmpty) rects = [b];
      }
      return PdfSearchHit(start: range.start, end: range.end, rects: rects);
    }).toList();
  }

  @override
  Future<Uint8List> flatten(Uint8List originalBytes, List<AnnotationStroke> annotations) async {
    return IsolatePdfProcessor.flattenInIsolate(originalBytes, annotations);
  }

  @override
  Future<void> close(PdfDocumentHandle handle) async {
    final doc = _open.remove(handle.id);
    if (doc != null) {
      try {
        await doc.dispose();
      } catch (e) {
        if (kDebugMode) debugPrint('PdfDocument dispose failed: $e');
      }
    }
  }
}
