import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/pdf/pdf_engine.dart';

/// High-performance annotation painter: draws strokes in PDF point space scaled to screen.
/// Uses saveLayer for highlighter multiply blend (matches backend ReviewPdf Multiply).
class PdfAnnotationPainter extends CustomPainter {
  final List<AnnotationStroke> strokes;
  final List<Offset>? currentStroke; // in-progress
  final String currentColor;
  final double currentThickness;
  final bool isHighlighter;
  final bool isLine;
  final bool isRectangle;
  final Offset? eraserPoint;
  final Size pdfSize; // points
  final Size widgetSize;

  PdfAnnotationPainter({
    required this.strokes,
    this.currentStroke,
    required this.currentColor,
    required this.currentThickness,
    required this.isHighlighter,
    this.isLine = false,
    this.isRectangle = false,
    this.eraserPoint,
    required this.pdfSize,
    required this.widgetSize,
  });

  double get _scaleX => widgetSize.width / pdfSize.width;
  double get _scaleY => widgetSize.height / pdfSize.height;

  Offset _toScreen(Offset pdfPt) => Offset(pdfPt.dx * _scaleX, pdfPt.dy * _scaleY);

  /// R-10: built screen-space paths are cached per stroke object so a
  /// repaint (eraser move, zoom chrome, sibling page rebuild) does not
  /// rebuild every stroke's smoothed path. Strokes are immutable, so a
  /// stroke's path only changes when the stroke object or the render
  /// scale changes — both are in the key. Bounded: cleared wholesale when
  /// it grows past the cap rather than tracking LRU order.
  static final Map<String, Path> _pathCache = {};

  Path _pathFor(AnnotationStroke s, List<Offset> pts) {
    final key = '${identityHashCode(s)}|${_scaleX.toStringAsFixed(3)}|${_scaleY.toStringAsFixed(3)}';
    final cached = _pathCache[key];
    if (cached != null) return cached;
    final path = _buildSmoothedPath(pts);
    if (_pathCache.length > 400) _pathCache.clear();
    _pathCache[key] = path;
    return path;
  }

  Path _buildSmoothedPath(List<Offset> pts) {
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    // Midpoint quadratic smoothing matching Vue strokeSmoothed
    for (var i = 1; i < pts.length - 1; i++) {
      final cx = pts[i].dx, cy = pts[i].dy;
      final ex = (pts[i].dx + pts[i + 1].dx) / 2;
      final ey = (pts[i].dy + pts[i + 1].dy) / 2;
      final tx = i == 1 ? pts[0].dx : (pts[i - 1].dx + pts[i].dx) / 2;
      final ty = i == 1 ? pts[0].dy : (pts[i - 1].dy + pts[i].dy) / 2;
      final c1x = tx + (2 / 3) * (cx - tx);
      final c1y = ty + (2 / 3) * (cy - ty);
      final c2x = ex + (2 / 3) * (cx - ex);
      final c2y = ey + (2 / 3) * (cy - ey);
      path.cubicTo(c1x, c1y, c2x, c2y, ex, ey);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    return path;
  }

  Color? _hexOrNull(String hex) {
    try {
      var h = hex.replaceAll('#', '');
      if (h.length == 3) h = h.split('').map((c) => c + c).join();
      if (!RegExp(r'^([0-9a-fA-F]{6})$').hasMatch(h)) return null;
      return Color(int.parse('FF$h', radix: 16));
    } catch (e) {
      if (kDebugMode) debugPrint('Invalid stroke colour "$hex": $e');
      return null;
    }
  }

  /// Free-text note: the text itself on a light backing box, anchored at
  /// the annotation point. TextPainter layout runs per repaint; text
  /// notes are few per page, unlike ink strokes, so no cache here.
  void _drawTextAnnotation(Canvas canvas, AnnotationStroke s, Color color) {
    final text = s.text;
    if (text == null || text.trim().isEmpty || s.points.isEmpty) return;
    final anchor = _toScreen(s.points.first);
    final fontSize = (s.fontSize ?? 16.0) * _scaleY;
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(color: color, fontSize: fontSize, height: 1.25)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: widgetSize.width - anchor.dx - 8);
    final box = Rect.fromLTWH(anchor.dx - 3, anchor.dy - 3, tp.width + 6, tp.height + 6);
    canvas.drawRect(box, Paint()..color = const Color(0xF2FFFFFF)..style = PaintingStyle.fill);
    canvas.drawRect(
      box,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    tp.paint(canvas, anchor);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Highlighter layer first (matches Vue/Backend: highlighters under pens)
    final highlightStrokes = strokes.where((s) => s.type == 'highlighter').toList();
    final penStrokes = strokes.where((s) => s.type != 'highlighter').toList();

    void draw(List<AnnotationStroke> list, {bool highlighter = false}) {
      // ponytail: ONE layer for all highlighters — saveLayer per stroke is
      // the priciest canvas op and janked every frame while ink is visible.
      final layered = highlighter && list.any((s) => s.points.length > 1);
      if (layered) canvas.saveLayer(null, Paint());
      for (final s in list) {
        if (s.points.isEmpty) continue;
        // A malformed color must kill one stroke, never the whole paint —
        // int.parse throws inside paint would blank the entire overlay.
        final color = _hexOrNull(s.color);
        if (color == null) continue;
        final paint = Paint()
          ..color = highlighter ? color.withValues(alpha: 0.42) : color
          ..strokeWidth = s.thickness * (_scaleX + _scaleY) / 2
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..blendMode = highlighter ? BlendMode.multiply : BlendMode.srcOver;

        final pts = s.points.map(_toScreen).toList();

        if (s.type == 'line' && pts.length >= 2) {
          canvas.drawLine(pts.first, pts.last, paint);
          continue;
        }

        if (s.isRectangle && pts.length >= 2) {
          canvas.drawRect(Rect.fromPoints(pts[0], pts[1]), paint);
          continue;
        }

        if (s.isText) {
          _drawTextAnnotation(canvas, s, color);
          continue;
        }

        if (pts.length == 1) {
          canvas.drawCircle(pts[0], paint.strokeWidth / 2, Paint()..color = paint.color..style = PaintingStyle.fill);
        } else {
          canvas.drawPath(_pathFor(s, pts), paint);
        }
      }
      if (layered) canvas.restore();
    }

    draw(highlightStrokes, highlighter: true);
    draw(penStrokes);

    // Current in-progress stroke
    if (currentStroke != null && currentStroke!.isNotEmpty) {
      final base = _hexOrNull(currentColor) ?? const Color(0xFFDC2626);
      final paint = Paint()
        ..color = base.withValues(alpha: isHighlighter ? 0.42 : 1.0)
        ..strokeWidth = currentThickness * (_scaleX + _scaleY) / 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      if (isLine && currentStroke!.length >= 2) {
        canvas.drawLine(currentStroke!.first, currentStroke!.last, paint);
      } else if (isRectangle && currentStroke!.length >= 2) {
        canvas.drawRect(Rect.fromPoints(currentStroke!.first, currentStroke!.last), paint);
      } else if (currentStroke!.length == 1) {
        canvas.drawCircle(currentStroke![0], paint.strokeWidth / 2, Paint()..color = paint.color..style = PaintingStyle.fill);
      } else {
        final path = Path()..moveTo(currentStroke![0].dx, currentStroke![0].dy);
        for (var i = 1; i < currentStroke!.length; i++) {
          path.lineTo(currentStroke![i].dx, currentStroke![i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }

    // Eraser visual indicator (red circle tracking position)
    if (eraserPoint != null) {
      const radius = 14.0;
      final fillPaint = Paint()
        ..color = const Color(0x26EF4444)
        ..style = PaintingStyle.fill;
      final borderPaint = Paint()
        ..color = const Color(0xFFEF4444)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      canvas.drawCircle(eraserPoint!, radius, fillPaint);
      canvas.drawCircle(eraserPoint!, radius, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant PdfAnnotationPainter old) =>
      old.strokes != strokes ||
      old.currentStroke != currentStroke ||
      old.currentColor != currentColor ||
      old.currentThickness != currentThickness ||
      old.isRectangle != isRectangle ||
      old.eraserPoint != eraserPoint ||
      old.widgetSize != widgetSize;
}
