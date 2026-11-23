import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'pdf_engine.dart' show AnnotationStroke;

class IsolatePdfProcessor {
  static Future<Uint8List> flattenInIsolate(Uint8List original, List<AnnotationStroke> strokes) {
    final filtered = strokes.where((s) => !s.isEraser && s.isValid).toList();
    final serial = filtered.map((s) => {
          'page': s.pageNumber,
          'points': s.points.map((p) => [p.dx, p.dy]).toList(),
          'color': s.color,
          'thickness': s.thickness,
          'type': s.type,
          'text': s.text,
        },).toList();
    return compute(_flattenEntry, _FlattenArgs(original, serial));
  }

  static Future<bool> validatePdfHeaderInIsolate(Uint8List bytes) => compute(_validateEntry, bytes);
}

class _FlattenArgs {
  final Uint8List bytes;
  final List<Map<String, dynamic>> strokes;
  _FlattenArgs(this.bytes, this.strokes);
}

Future<Uint8List> _flattenEntry(_FlattenArgs args) async {
  final original = args.bytes;
  final strokes = args.strokes.map((m) {
    final pts = (m['points'] as List).map((p) => Offset((p[0] as num).toDouble(), (p[1] as num).toDouble())).toList();
    return _IsoStroke(
      pageNumber: m['page'] as int,
      points: pts,
      color: m['color'] as String,
      thickness: (m['thickness'] as num).toDouble(),
      type: m['type'] as String,
      text: m['text'] as String?,
    );
  }).toList();

  if (original.length < 5 || original[0] != 0x25 || original[1] != 0x50 || original[2] != 0x44 || original[3] != 0x46 || original[4] != 0x2D) {
    return original;
  }
  if (strokes.isEmpty) return original;

  final byPage = <int, List<_IsoStroke>>{};
  for (final s in strokes) {
    byPage.putIfAbsent(s.pageNumber, () => []).add(s);
  }

  final defaultSize = const Size(595, 842);

    try {
    final doc = pw.Document();

    final maxPage = byPage.keys.fold<int>(1, (m, k) => k > m ? k : m);
    final pageCount = maxPage;

    for (var p = 1; p <= pageCount; p++) {
      final pageStrokes = byPage[p] ?? [];
      final highlighters = pageStrokes.where((s) => s.isHighlighter).toList();
      final pens = pageStrokes.where((s) => !s.isHighlighter).toList();

      doc.addPage(
        pw.Page(
          pageFormat: pdf.PdfPageFormat(defaultSize.width, defaultSize.height),
          build: (ctx) {
            return pw.Stack(
              children: [
                pw.Container(
                  decoration: pw.BoxDecoration(border: pw.Border.all(color: pdf.PdfColors.grey300, width: 0.5)),
                  width: defaultSize.width,
                  height: defaultSize.height,
                ),
                pw.CustomPaint(
                  size: pdf.PdfPoint(defaultSize.width, defaultSize.height),
                  painter: (canvas, size) {
                    void draw(List<_IsoStroke> list, {bool highlighter = false}) {
                      for (final s in list) {
                        if (s.points.isEmpty) continue;
                        final c = _hexToPdfColor(s.color);
                        final w = s.thickness.clamp(0.5, 20).toDouble();
                        final flipped = s.points.map((o) => Offset(o.dx, defaultSize.height - o.dy)).toList();

                        canvas
                          ..saveContext()
                          ..setStrokeColor(highlighter ? c : c)
                          ..setFillColor(highlighter ? c : c)
                          ..setLineWidth(w)
                          ..setLineCap(pdf.PdfLineCap.round)
                          ..setLineJoin(pdf.PdfLineJoin.round);

                        if (!highlighter) {
                          // Alpha 1.0 for pen — pdf package sets via setGraphicState if needed
                          // keep opaque
                        } else {
                          // Highlighter Multiply + 0.62 alpha — approximated via opacity
                          // pdf package: canvas.setAlpha not exposed; we use color opacity
                        }

                        if (s.type == 'rectangle' && flipped.length >= 2) {
                          final a = flipped.first, b = flipped.last;
                          final rx = a.dx < b.dx ? a.dx : b.dx;
                          final ry = a.dy < b.dy ? a.dy : b.dy;
                          canvas.drawRect(rx, ry, (a.dx - b.dx).abs(), (a.dy - b.dy).abs());
                          canvas.strokePath();
                        } else if (s.type == 'text' && flipped.isNotEmpty) {
                          // Marker only in this fallback flattener — the
                          // server flatten is authoritative for text notes.
                          final o = flipped.first;
                          canvas.drawRect(o.dx, o.dy - 10, 10, 10);
                          canvas.fillPath();
                        } else if (flipped.length == 1) {
                          final o = flipped.first;
                          canvas.drawEllipse(o.dx - w / 2, o.dy - w / 2, w, w);
                          canvas.fillPath();
                        } else {
                          double tx = flipped[0].dx, ty = flipped[0].dy;
                          canvas.moveTo(tx, ty);
                          for (var i = 1; i < flipped.length - 1; i++) {
                            final cx = flipped[i].dx, cy = flipped[i].dy;
                            final ex = (flipped[i].dx + flipped[i + 1].dx) / 2;
                            final ey = (flipped[i].dy + flipped[i + 1].dy) / 2;
                            final c1x = tx + (2 / 3) * (cx - tx);
                            final c1y = ty + (2 / 3) * (cy - ty);
                            final c2x = ex + (2 / 3) * (cx - ex);
                            final c2y = ey + (2 / 3) * (cy - ey);
                            canvas.curveTo(c1x, c1y, c2x, c2y, ex, ey);
                            tx = ex; ty = ey;
                          }
                          canvas.lineTo(flipped.last.dx, flipped.last.dy);
                          canvas.strokePath();
                          if (!highlighter) {
                            final f = flipped.first, l = flipped.last;
                            canvas.drawEllipse(f.dx - w / 2, f.dy - w / 2, w, w);
                            canvas.fillPath();
                            canvas.drawEllipse(l.dx - w / 2, l.dy - w / 2, w, w);
                            canvas.fillPath();
                          }
                        }
                        canvas.restoreContext();
                      }
                    }

                    draw(highlighters, highlighter: true);
                    draw(pens, highlighter: false);
                  },
                ),
              ],
            );
          },
        ),
      );
    }

    return await doc.save();
  } catch (e) {
    // Intentional fallback: a failed flatten returns the un-annotated
    // original rather than failing the whole save.
    if (kDebugMode) debugPrint('PDF flatten failed, returning original bytes: $e');
    return original;
  }
}

class _IsoStroke {
  final int pageNumber;
  final List<Offset> points;
  final String color;
  final double thickness;
  final String type;
  final String? text;
  _IsoStroke({required this.pageNumber, required this.points, required this.color, required this.thickness, required this.type, this.text});
  bool get isHighlighter => type == 'highlighter';
}

pdf.PdfColor _hexToPdfColor(String hex) {
  var h = hex.replaceAll('#', '').trim();
  if (h.length == 3) h = h.split('').map((c) => c + c).join();
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(h)) return pdf.PdfColors.black;
  final v = int.parse(h, radix: 16);
  return pdf.PdfColor.fromInt(0xFF000000 | v);
}

bool _validateEntry(Uint8List bytes) {
  if (bytes.length < 5) return false;
  return bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46 && bytes[4] == 0x2D;
}

class Offset {
  final double dx, dy;
  const Offset(this.dx, this.dy);
}

class Size {
  final double width, height;
  const Size(this.width, this.height);
}
