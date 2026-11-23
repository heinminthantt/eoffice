import 'package:flutter/material.dart';
import '../../../../core/pdf/pdf_engine.dart';

/// Paints search-hit rectangles over a rendered page.
///
/// Hit rects arrive in PDF points with a top-left origin (the engine
/// converts PDFium's bottom-left rects), so mapping to widget space
/// is a plain scale by widgetSize / pdfSize — the same transform the
/// annotation painter uses for stroke points.
class SearchHighlightPainter extends CustomPainter {
  final List<PdfSearchHit> hits;

  /// Index into [hits] of the match the user is currently on; drawn
  /// in a stronger colour than the rest.
  final int? activeIndex;
  final Size pdfSize;
  final Size widgetSize;

  const SearchHighlightPainter({
    required this.hits,
    required this.pdfSize,
    required this.widgetSize,
    this.activeIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (pdfSize.width <= 0 || pdfSize.height <= 0) return;
    final sx = widgetSize.width / pdfSize.width;
    final sy = widgetSize.height / pdfSize.height;
    final normal = Paint()..color = const Color(0x55FFD60A); // translucent yellow
    final active = Paint()..color = const Color(0x88FF8A00); // stronger orange
    for (var i = 0; i < hits.length; i++) {
      final paint = i == activeIndex ? active : normal;
      for (final r in hits[i].rects) {
        canvas.drawRect(
          Rect.fromLTRB(r.left * sx, r.top * sy, r.right * sx, r.bottom * sy),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant SearchHighlightPainter old) =>
      old.hits != hits ||
      old.activeIndex != activeIndex ||
      old.pdfSize != pdfSize ||
      old.widgetSize != widgetSize;
}
