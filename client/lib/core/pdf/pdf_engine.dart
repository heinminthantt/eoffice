import 'dart:typed_data';
import 'dart:ui' as ui;

abstract class PdfEngine {
  Future<PdfDocumentHandle> open(Uint8List bytes, {String? password, String? sourceName});
  Future<ui.Image> renderPage(PdfDocumentHandle doc, int pageNumber, {double scale = 2.0});
  int pageCount(PdfDocumentHandle doc);
  Future<ui.Size> pageSize(PdfDocumentHandle doc, int pageNumber);
  Future<Uint8List> flatten(Uint8List originalBytes, List<AnnotationStroke> annotations);
  Future<void> close(PdfDocumentHandle doc);
}

class PdfDocumentHandle {
  final String id;
  final int pages;
  final String? sourceName;
  PdfDocumentHandle(this.id, this.pages, {this.sourceName});
}

class AnnotationStroke {
  final int pageNumber;
  final List<ui.Offset> points;
  final String color;
  final double thickness;
  final String type;

  const AnnotationStroke({
    required this.pageNumber,
    required this.points,
    required this.color,
    required this.thickness,
    required this.type,
  });

  bool get isEraser => type == 'eraser';
  bool get isHighlighter => type == 'highlighter';

  bool get isValid => pageNumber >= 1 && points.isNotEmpty && thickness > 0 && thickness < 100 && _isValidHex(color);

  static bool _isValidHex(String c) {
    final h = c.replaceAll('#', '');
    return RegExp(r'^([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$').hasMatch(h);
  }

  Map<String, dynamic> toJson() => {
        'page_number': pageNumber,
        'stroke_points': points.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
        'color': color,
        'thickness': thickness,
        // Server contract (mirrors web: lines are sent as 2-point pen paths)
        // only knows pen/highlighter/eraser — 'line' would 422 the whole save.
        'annotation_type': type == 'line' ? 'pen' : type,
      };

  /// Laravel decimal casts serialize numbers as strings ("3.00"); a plain
  /// `as num` cast throws on those and one bad stroke empties the overlay.
  /// Non-finite values (NaN/Infinity — `double.tryParse('NaN')` succeeds!)
  /// are rejected too: one NaN point poisons the whole canvas path and
  /// blanks every annotation on the page.
  static double? _asDouble(dynamic v) {
    if (v is num) return v.isFinite ? v.toDouble() : null;
    if (v is String) {
      final d = double.tryParse(v);
      return (d != null && d.isFinite) ? d : null;
    }
    return null;
  }

  static int _asInt(dynamic v, {required int fallback}) {
    if (v is num) return v.isFinite ? v.toInt() : fallback;
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  factory AnnotationStroke.fromJson(Map<String, dynamic> j) {
    final raw = j['stroke_points'] as List? ?? [];
    // Unparseable points are dropped, never coerced to Offset.zero — a
    // zero-point paints a phantom dot at the page origin.
    final pts = raw.map<ui.Offset?>((e) {
      if (e is Map) {
        final x = _asDouble(e['x']);
        final y = _asDouble(e['y']);
        if (x != null && y != null) return ui.Offset(x, y);
      }
      return null;
    }).whereType<ui.Offset>().toList();
    return AnnotationStroke(
      pageNumber: _asInt(j['page_number'], fallback: 1),
      points: pts,
      color: (j['color'] as String?) ?? '#111827',
      thickness: _asDouble(j['thickness']) ?? 2.0,
      type: (j['annotation_type'] as String?) ?? 'pen',
    );
  }
}

class PdfEngineException implements Exception {
  final String message;
  final String? code;
  PdfEngineException(this.message, {this.code});
  @override
  String toString() => 'PdfEngineException($code): $message';
}
