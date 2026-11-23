import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/pdf/pdf_engine.dart';
import 'package:secure_document_review/features/pdf_viewer/logic/page_layout.dart';
import 'package:secure_document_review/features/pdf_viewer/logic/pdf_search_controller.dart';

// Batch 10 navigation math: cumulative offsets must come from each
// page's OWN size (R-6). Fixture mixes portrait and landscape pages —
// with the old equal-height interpolation every target after the
// landscape page lands on the wrong page.
void main() {
  // A4 portrait, A4 landscape, A4 portrait.
  const sizes = [Size(595, 842), Size(842, 595), Size(595, 842)];

  group('page_layout', () {
    test('display width follows the PdfPageView rules', () {
      // Narrow list: width - 24, times zoom.
      expect(pdfPageDisplayWidth(listWidth: 400, zoom: 1), 376);
      expect(pdfPageDisplayWidth(listWidth: 400, zoom: 2), 752);
      // Wide list: capped at the 760 base.
      expect(pdfPageDisplayWidth(listWidth: 1200, zoom: 1), 760);
      // Clamps.
      expect(pdfPageDisplayWidth(listWidth: 200, zoom: 1), 240);
      expect(pdfPageDisplayWidth(listWidth: 400, zoom: 10), 3200);
    });

    test('cumulative offsets use per-page heights', () {
      final offsets = pdfCumulativeOffsets(sizes, listWidth: 400, zoom: 1);
      // Page heights at width 376: p1 376*842/595, p2 376*595/842,
      // p3 same as p1; each item adds 20 of margin; list top pad 16.
      final h1 = 376 * 842 / 595 + 20;
      final h2 = 376 * 595 / 842 + 20;
      expect(offsets.length, 4);
      expect(offsets[0], 16);
      expect(offsets[1], closeTo(16 + h1, 1e-9));
      expect(offsets[2], closeTo(16 + h1 + h2, 1e-9));
      expect(offsets[3], closeTo(16 + h1 + h2 + h1, 1e-9));
      // The landscape page is much shorter than its neighbours — the
      // whole point of per-page offsets.
      expect(h2, lessThan(h1 * 0.6));
    });

    test('pageAtOffset resolves the page containing a scroll offset', () {
      final offsets = pdfCumulativeOffsets(sizes, listWidth: 400, zoom: 1);
      expect(pdfPageAtOffset(offsets, 0), 1);
      expect(pdfPageAtOffset(offsets, offsets[1] - 2), 1);
      expect(pdfPageAtOffset(offsets, offsets[1]), 2);
      expect(pdfPageAtOffset(offsets, offsets[2] + 10), 3);
      expect(pdfPageAtOffset(offsets, offsets[3] + 500), 3);
    });

    test('fit-page budget caps the effective width', () {
      const page = Size(595, 842);
      // Budget 400 tall: width must shrink so height fits.
      final w = pdfEffectivePageWidth(
        page,
        listWidth: 400,
        zoom: 1,
        fitHeightBudget: 400,
      );
      expect(w, closeTo(400 * 595 / 842, 1e-9));
      expect(pdfPageItemHeight(page, listWidth: 400, zoom: 1, fitHeightBudget: 400),
          closeTo(400 + 20, 1e-9));
      // A generous budget changes nothing.
      expect(
        pdfEffectivePageWidth(page, listWidth: 400, zoom: 1, fitHeightBudget: 5000),
        pdfPageDisplayWidth(listWidth: 400, zoom: 1),
      );
    });
  });

  group('PdfSearchController', () {
    PdfSearchHit hit(int start) =>
        PdfSearchHit(start: start, end: start + 3, rects: const []);

    PdfSearchController make(Map<int, List<PdfSearchHit>> byPage, int total) {
      return PdfSearchController(
        totalPages: total,
        searchPage: (page, q) async => byPage[page] ?? const [],
      );
    }

    test('streams matches across pages and completes', () async {
      final c = make({1: [hit(0), hit(10)], 3: [hit(5)]}, 3);
      addTearDown(c.dispose);
      await c.search('foo');
      expect(c.completed, isTrue);
      expect(c.isSearching, isFalse);
      expect(c.matches.length, 3);
      expect(c.matches.map((m) => m.pageNumber), [1, 1, 3]);
      expect(c.currentIndex, 0);
      expect(c.hitsForPage(1).length, 2);
      expect(c.hitsForPage(2), isEmpty);
    });

    test('next/previous wrap around the match list', () async {
      final c = make({1: [hit(0)], 2: [hit(0)]}, 2);
      addTearDown(c.dispose);
      await c.search('x');
      expect(c.next()!.pageNumber, 2);
      expect(c.next()!.pageNumber, 1); // wrapped
      expect(c.previous()!.pageNumber, 2); // wrapped back
      expect(c.activeHitIndexOnPage(2), 0);
      expect(c.activeHitIndexOnPage(1), isNull);
    });

    test('a page whose text load throws does not kill the scan', () async {
      final c = PdfSearchController(
        totalPages: 3,
        searchPage: (page, q) async {
          if (page == 2) throw StateError('no text layer');
          return page == 3 ? [hit(1)] : const [];
        },
      );
      addTearDown(c.dispose);
      await c.search('x');
      expect(c.completed, isTrue);
      expect(c.matches.single.pageNumber, 3);
    });

    test('empty query clears results', () async {
      final c = make({1: [hit(0)]}, 1);
      addTearDown(c.dispose);
      await c.search('x');
      expect(c.matches, isNotEmpty);
      await c.search('  ');
      expect(c.matches, isEmpty);
      expect(c.currentIndex, isNull);
    });
  });
}
