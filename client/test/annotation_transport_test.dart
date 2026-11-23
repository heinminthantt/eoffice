import 'dart:ui' show Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/pdf/pdf_engine.dart';

// The annotation round-trip contract with the Laravel backend:
// - Laravel `decimal` casts serialize numbers as STRINGS ("3.00"); parsing
//   must tolerate those (a throwing cast emptied the whole overlay, so
//   reviewed docs showed no annotations until the flattened PDF was opened).
// - Contract v2 (Batch 9): the server accepts line natively, so line
//   strokes now travel as 'line' (in v1 they were re-mapped to 2-point
//   pen paths because a real 'line' type 422'd the whole save).
void main() {
  Map<String, dynamic> serverShape({
    Object? pageNumber = 2,
    Object? thickness = '3.00',
    Object? x = '12.3400',
    Object? y = '56.7800',
    String type = 'pen',
  }) =>
      {
        'page_number': pageNumber,
        'stroke_points': [
          {'x': x, 'y': y},
          {'x': 20, 'y': 60},
        ],
        'color': '#dc2626',
        'thickness': thickness,
        'annotation_type': type,
      };

  test('fromJson parses Laravel decimal-string numbers without throwing', () {
    final s = AnnotationStroke.fromJson(serverShape());
    expect(s.pageNumber, 2);
    expect(s.thickness, closeTo(3.0, 1e-9));
    expect(s.points.length, 2);
    expect(s.points.first, const Offset(12.34, 56.78));
    expect(s.isValid, isTrue);
  });

  test('fromJson falls back sanely on garbage', () {
    final s = AnnotationStroke.fromJson({
      'page_number': 'NaN',
      'stroke_points': [
        {'x': 'bad', 'y': null},
      ],
      'color': '#dc2626',
      'thickness': 'bad',
      'annotation_type': 'pen',
    });
    expect(s.pageNumber, 1);
    expect(s.thickness, 2.0);
    expect(s.points, isEmpty);
  });

  test('toJson sends line strokes as line (contract v2)', () {
    final line = AnnotationStroke(
      pageNumber: 1,
      points: const [Offset(0, 0), Offset(10, 10)],
      color: '#dc2626',
      thickness: 3,
      type: 'line',
    );
    expect(line.toJson()['annotation_type'], 'line');

    final pen = AnnotationStroke(
      pageNumber: 1,
      points: const [Offset(0, 0)],
      color: '#dc2626',
      thickness: 3,
      type: 'pen',
    );
    expect(pen.toJson()['annotation_type'], 'pen');

    final hl = AnnotationStroke(
      pageNumber: 1,
      points: const [Offset(0, 0)],
      color: '#ffd60a',
      thickness: 16,
      type: 'highlighter',
    );
    expect(hl.toJson()['annotation_type'], 'highlighter');
  });
}
