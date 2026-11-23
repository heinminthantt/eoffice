import 'dart:ui' show Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/pdf/pdf_engine.dart';
import 'package:secure_document_review/features/pdf_viewer/logic/annotation_commands.dart';

// Annotation contract v2 + command stack (Batch 9):
// - line / rectangle / text travel in the shared envelope with their own
//   payloads; pen / highlighter / eraser payloads are unchanged from v1.
// - Old server rows (incl. rect/text rows with empty stroke_points) load.
// - The eraser is an undoable command; one drag = one undo step.
void main() {
  AnnotationStroke stroke(String type, List<Offset> pts, {String? text, double? fontSize}) =>
      AnnotationStroke(
        pageNumber: 1,
        points: pts,
        color: '#2563eb',
        thickness: 3,
        type: type,
        text: text,
        fontSize: fontSize,
      );

  group('model round-trip', () {
    test('line keeps its type and two endpoints', () {
      final line = stroke('line', const [Offset(0, 0), Offset(10, 10)]);
      final json = line.toJson();
      expect(json['annotation_type'], 'line');
      expect((json['stroke_points'] as List).length, 2);
      final back = AnnotationStroke.fromJson(json);
      expect(back.type, 'line');
      expect(back.points.length, 2);
    });

    test('rectangle derives x/y/width/height from its corners', () {
      final rect = stroke('rectangle', const [Offset(50, 60), Offset(170, 140)]);
      final json = rect.toJson();
      expect(json['annotation_type'], 'rectangle');
      expect(json['x'], 50.0);
      expect(json['y'], 60.0);
      expect(json['width'], 120.0);
      expect(json['height'], 80.0);
      expect(rect.isValid, isTrue);
    });

    test('rectangle row with only rect columns loads its corners', () {
      final back = AnnotationStroke.fromJson({
        'page_number': 1,
        'stroke_points': <dynamic>[],
        'x': '50.0000',
        'y': '60.0000',
        'width': '120.0000',
        'height': '80.0000',
        'color': '#2563eb',
        'thickness': '3.00',
        'annotation_type': 'rectangle',
      });
      expect(back.points, [const Offset(50, 60), const Offset(170, 140)]);
      expect(back.rect?.width, 120.0);
    });

    test('text note round-trips text and font size', () {
      final note = stroke('text', const [Offset(40, 90)], text: 'Check this', fontSize: 18);
      final json = note.toJson();
      expect(json['annotation_type'], 'text');
      expect(json['text'], 'Check this');
      expect(json['font_size'], 18.0);
      expect(json['x'], 40.0);
      expect(json['y'], 90.0);
      final back = AnnotationStroke.fromJson(json);
      expect(back.text, 'Check this');
      expect(back.fontSize, 18.0);
      expect(back.points, [const Offset(40, 90)]);
      expect(back.isValid, isTrue);
    });

    test('pen payload is byte-compatible with v1 keys', () {
      final pen = stroke('pen', const [Offset(1, 2)]);
      expect(
        pen.toJson().keys.toSet(),
        {'page_number', 'stroke_points', 'color', 'thickness', 'annotation_type'},
      );
    });
  });

  group('command stack', () {
    test('add then undo then redo', () {
      final pen = stroke('pen', const [Offset(0, 0), Offset(5, 5)]);
      final cmd = AddAnnotationCommand(pen);
      var list = cmd.apply(const []);
      expect(list, [pen]);
      list = cmd.revert(list);
      expect(list, isEmpty);
      list = cmd.apply(list);
      expect(list, [pen]);
    });

    test('erase is undoable and restores original order', () {
      final a = stroke('pen', const [Offset(0, 0)]);
      final b = stroke('pen', const [Offset(50, 50)]);
      final c = stroke('pen', const [Offset(90, 90)]);
      final all = [a, b, c];
      final hits = strokesHitByEraser(all, 1, const [Offset(52, 48)]);
      expect(hits.map((h) => h.$2), [b]);
      final cmd = RemoveAnnotationsCommand(hits, label: 'erase');
      final after = cmd.apply(all);
      expect(after, [a, c]);
      expect(cmd.revert(after), [a, b, c]);
      expect(cmd.apply(cmd.revert(after)), [a, c]);
    });

    test('eraser bbox pre-check skips far strokes', () {
      final far = stroke('pen', const [Offset(500, 500), Offset(520, 520)]);
      expect(strokesHitByEraser([far], 1, const [Offset(0, 0)]), isEmpty);
      // Other page is never hit.
      expect(strokesHitByEraser([far], 2, const [Offset(510, 510)]), isEmpty);
    });

    test('absorb merges a second drag segment with remapped indices', () {
      final a = stroke('pen', const [Offset(0, 0)]);
      final b = stroke('pen', const [Offset(10, 0)]);
      final c = stroke('pen', const [Offset(20, 0)]);
      final d = stroke('pen', const [Offset(30, 0)]);
      final all = [a, b, c, d];
      // First segment removes b (index 1 in the full list).
      final first = RemoveAnnotationsCommand([(1, b)], label: 'erase');
      final afterFirst = first.apply(all);
      expect(afterFirst, [a, c, d]);
      // Second segment removes d, which sits at index 2 in afterFirst.
      final second = RemoveAnnotationsCommand([(2, d)], label: 'erase');
      first.absorb(second);
      // The merged command must revert to the full original list and
      // re-apply to the fully erased list.
      expect(first.revert(first.apply(all)), all);
      expect(first.apply(all), [a, c]);
    });
  });
}
