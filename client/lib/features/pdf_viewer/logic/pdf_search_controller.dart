import 'package:flutter/foundation.dart';
import '../../../core/pdf/pdf_engine.dart';

/// One search hit in the document: the engine-level [hit] plus the
/// 1-based page it was found on.
class PdfSearchMatch {
  final int pageNumber;
  final PdfSearchHit hit;
  const PdfSearchMatch({required this.pageNumber, required this.hit});
}

/// Page-by-page text search over the engine's text layer.
///
/// Pages are searched sequentially and matches stream in as each page
/// completes, so the first hits are usable long before a 200-page
/// document is fully scanned, and starting a search never blocks the
/// viewer. A generation counter makes stale searches harmless: typing
/// a new query simply supersedes the old scan.
class PdfSearchController extends ChangeNotifier {
  PdfSearchController({
    required Future<List<PdfSearchHit>> Function(int pageNumber, String query) searchPage,
    required this.totalPages,
  }) : _searchPage = searchPage;

  final Future<List<PdfSearchHit>> Function(int pageNumber, String query) _searchPage;
  final int totalPages;

  String query = '';
  List<PdfSearchMatch> matches = const [];
  int? currentIndex;
  bool isSearching = false;

  /// True once a scan for the current [query] has run to completion
  /// (as opposed to still streaming, or no search having run at all).
  bool completed = false;

  int _generation = 0;

  PdfSearchMatch? get current =>
      (currentIndex != null && currentIndex! >= 0 && currentIndex! < matches.length)
          ? matches[currentIndex!]
          : null;

  /// Hits on one page, for the page view's highlight layer.
  List<PdfSearchHit> hitsForPage(int pageNumber) =>
      matches.where((m) => m.pageNumber == pageNumber).map((m) => m.hit).toList();

  /// The hit index (into the page's own hit list) of the current
  /// match when it sits on [pageNumber], else null. The page view
  /// compares by identity of position, not by re-searching.
  int? activeHitIndexOnPage(int pageNumber) {
    final c = current;
    if (c == null || c.pageNumber != pageNumber) return null;
    final pageHits = hitsForPage(pageNumber);
    for (var i = 0; i < pageHits.length; i++) {
      if (identical(pageHits[i], c.hit) || pageHits[i].start == c.hit.start) return i;
    }
    return null;
  }

  Future<void> search(String q) async {
    final gen = ++_generation;
    query = q;
    matches = const [];
    currentIndex = null;
    completed = false;
    if (q.trim().isEmpty || totalPages <= 0) {
      isSearching = false;
      completed = q.trim().isEmpty;
      notifyListeners();
      return;
    }
    isSearching = true;
    notifyListeners();

    final found = <PdfSearchMatch>[];
    for (var page = 1; page <= totalPages; page++) {
      if (gen != _generation) return; // superseded or cleared
      try {
        final hits = await _searchPage(page, q);
        if (gen != _generation) return;
        if (hits.isNotEmpty) {
          found.addAll(hits.map((h) => PdfSearchMatch(pageNumber: page, hit: h)));
          matches = List.unmodifiable(found);
          currentIndex ??= 0;
          notifyListeners();
        }
      } catch (_) {
        // A page without a readable text layer (scan, corrupt) yields
        // no hits; the scan continues with the next page.
      }
    }
    if (gen != _generation) return;
    isSearching = false;
    completed = true;
    if (matches.isEmpty) currentIndex = null;
    notifyListeners();
  }

  /// Move to the next match, wrapping at the end. Returns the new
  /// current match so the caller can jump to its page.
  PdfSearchMatch? next() {
    if (matches.isEmpty) return null;
    currentIndex = ((currentIndex ?? -1) + 1) % matches.length;
    notifyListeners();
    return matches[currentIndex!];
  }

  /// Move to the previous match, wrapping at the start.
  PdfSearchMatch? previous() {
    if (matches.isEmpty) return null;
    currentIndex = ((currentIndex ?? 0) - 1 + matches.length) % matches.length;
    notifyListeners();
    return matches[currentIndex!];
  }

  void clear() {
    _generation++;
    query = '';
    matches = const [];
    currentIndex = null;
    isSearching = false;
    completed = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
