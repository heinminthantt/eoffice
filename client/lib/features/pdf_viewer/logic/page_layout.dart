import 'dart:ui';

/// Pure page-geometry math for the viewer's vertical page list.
///
/// Everything here mirrors the layout PdfPageView actually builds:
/// a page's display width is 760 on wide lists (> 800) and list
/// width - 24 otherwise, times zoom, clamped to 240..3200; each list
/// item adds PdfPageView's 10 + 10 vertical margin. Navigation,
/// scrubber and thumbnail jumps must all read this one implementation
/// so they can never drift apart (R-6: the old code interpolated over
/// maxScrollExtent and assumed every page had the same height).

/// The list's top padding in PdfViewerScreen.
const double pdfListTopPadding = 16;

/// Display width of a page at [zoom], before any fit-page cap.
double pdfPageDisplayWidth({required double listWidth, required double zoom}) {
  final baseW = listWidth > 800 ? 760.0 : listWidth - 24;
  return (baseW * zoom).clamp(240.0, 3200.0).toDouble();
}

/// The width a page is actually laid out at. When [fitHeightBudget]
/// is given (fit-page mode), the width is additionally capped so the
/// whole page height fits inside that budget; zoom can still widen
/// the page up to the cap.
double pdfEffectivePageWidth(
  Size pdfSize, {
  required double listWidth,
  required double zoom,
  double? fitHeightBudget,
}) {
  var w = pdfPageDisplayWidth(listWidth: listWidth, zoom: zoom);
  if (fitHeightBudget != null &&
      fitHeightBudget > 0 &&
      pdfSize.width > 0 &&
      pdfSize.height > 0) {
    final wFit = fitHeightBudget * pdfSize.width / pdfSize.height;
    if (wFit < w) w = wFit;
  }
  return w;
}

/// Total vertical space one page item occupies in the list: the page
/// itself plus the 20 of vertical margin around it.
double pdfPageItemHeight(
  Size pdfSize, {
  required double listWidth,
  required double zoom,
  double? fitHeightBudget,
}) {
  if (pdfSize.width <= 0 || pdfSize.height <= 0) return 20;
  final w = pdfEffectivePageWidth(
    pdfSize,
    listWidth: listWidth,
    zoom: zoom,
    fitHeightBudget: fitHeightBudget,
  );
  return w * pdfSize.height / pdfSize.width + 20;
}

/// Cumulative scroll offsets built from each page's OWN size:
/// offsets[i] is where page i + 1 starts in the list (including the
/// top padding). The returned list has pageSizes.length + 1 entries;
/// the last entry is the end of the final page.
List<double> pdfCumulativeOffsets(
  List<Size> pageSizes, {
  required double listWidth,
  required double zoom,
  double? fitHeightBudget,
  double topPadding = pdfListTopPadding,
}) {
  final offsets = <double>[topPadding];
  var acc = topPadding;
  for (final s in pageSizes) {
    acc += pdfPageItemHeight(
      s,
      listWidth: listWidth,
      zoom: zoom,
      fitHeightBudget: fitHeightBudget,
    );
    offsets.add(acc);
  }
  return offsets;
}

/// The 1-based page whose item contains scroll offset [pixels].
/// [offsets] is a list from [pdfCumulativeOffsets]; offsets beyond
/// either end clamp to the first/last page.
int pdfPageAtOffset(List<double> offsets, double pixels) {
  if (offsets.length < 2) return 1;
  var page = 1;
  for (var i = 0; i < offsets.length - 1; i++) {
    if (pixels >= offsets[i] - 1) page = i + 1;
  }
  return page;
}
