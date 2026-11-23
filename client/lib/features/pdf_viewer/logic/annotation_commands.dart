import 'dart:ui' show Offset, Rect;
import '../../../core/pdf/pdf_engine.dart';

/// Undo/redo command stack for annotations (Xodo-style spec §2.2).
///
/// Every mutation of the annotation list is an [AnnotationCommand] that
/// knows how to apply and revert itself against a stroke list. This is
/// what makes the eraser undoable: erased strokes are snapshotted with
/// their original indices instead of being dropped permanently (R-9).
abstract class AnnotationCommand {
  /// Apply the mutation, returning the new list.
  List<AnnotationStroke> apply(List<AnnotationStroke> strokes);

  /// Revert the mutation, returning the previous list.
  List<AnnotationStroke> revert(List<AnnotationStroke> strokes);
}

class AddAnnotationCommand implements AnnotationCommand {
  final AnnotationStroke annotation;
  const AddAnnotationCommand(this.annotation);

  @override
  List<AnnotationStroke> apply(List<AnnotationStroke> strokes) => [...strokes, annotation];

  @override
  List<AnnotationStroke> revert(List<AnnotationStroke> strokes) {
    final next = [...strokes];
    final i = next.lastIndexWhere((s) => identical(s, annotation));
    if (i >= 0) next.removeAt(i);
    return next;
  }
}

/// Removal of one or more strokes (eraser pass, clear-page). Stores the
/// removed strokes with their indices so revert restores the exact
/// original ordering. Consecutive eraser moves within one gesture are
/// merged into a single command by the controller, so one undo restores
/// everything a single drag erased.
class RemoveAnnotationsCommand implements AnnotationCommand {
  /// Removed strokes paired with their index in the pre-removal list,
  /// sorted ascending by index.
  final List<(int, AnnotationStroke)> removed;
  final String label;

  RemoveAnnotationsCommand(List<(int, AnnotationStroke)> removed, {this.label = 'remove'})
      : removed = [...removed]..sort((a, b) => a.$1.compareTo(b.$1));

  bool get isEmpty => removed.isEmpty;

  /// Merge another removal (indices relative to the list AFTER this
  /// command applied) into this command, remapping its indices back to
  /// the pre-removal list so revert stays exact.
  void absorb(RemoveAnnotationsCommand other) {
    if (other.removed.isEmpty) return;
    // A stroke at post-removal index j sits at pre-removal index
    // j + (number of already-removed indices <= that position). Walk the
    // merged set in ascending order to compute the mapping.
    final taken = removed.map((e) => e.$1).toSet();
    for (final (j, stroke) in other.removed) {
      var pre = j;
      for (final t in taken) {
        if (t <= pre) pre++;
      }
      removed.add((pre, stroke));
      taken.add(pre);
    }
    removed.sort((a, b) => a.$1.compareTo(b.$1));
  }

  @override
  List<AnnotationStroke> apply(List<AnnotationStroke> strokes) {
    final drop = removed.map((e) => e.$2).toSet();
    return strokes.where((s) => !drop.contains(s)).toList();
  }

  @override
  List<AnnotationStroke> revert(List<AnnotationStroke> strokes) {
    final next = [...strokes];
    for (final (index, stroke) in removed) {
      next.insert(index.clamp(0, next.length), stroke);
    }
    return next;
  }
}

/// Eraser hit test with a bounding-box pre-check (R-9 performance half):
/// a stroke whose bbox, expanded by [radius], does not contain any eraser
/// sample point is skipped without scanning its points. Returns the hit
/// strokes paired with their indices in [strokes].
List<(int, AnnotationStroke)> strokesHitByEraser(
  List<AnnotationStroke> strokes,
  int pageNumber,
  List<Offset> eraserPoints, {
  double radius = 20,
}) {
  final hits = <(int, AnnotationStroke)>[];
  for (var i = 0; i < strokes.length; i++) {
    final s = strokes[i];
    if (s.pageNumber != pageNumber || s.points.isEmpty) continue;
    // Coarse bbox pre-check.
    var minX = double.infinity, minY = double.infinity;
    var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final p in s.points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy > maxY) maxY = p.dy;
    }
    // Text annotations anchor at a point but paint a box to the right and
    // below it; widen their hit box so the eraser can actually catch them.
    if (s.isText) {
      maxX += 160;
      maxY += (s.fontSize ?? 16) * 1.6;
    }
    final box = Rect.fromLTRB(minX - radius, minY - radius, maxX + radius, maxY + radius);
    var hit = false;
    for (final ep in eraserPoints) {
      if (!box.contains(ep)) continue;
      // Point-level check only for strokes that passed the bbox gate.
      for (final ap in s.points) {
        if ((ap - ep).distance < radius) {
          hit = true;
          break;
        }
      }
      // A text note is hit when the eraser is anywhere in its painted box.
      if (!hit && s.isText) hit = true;
      if (hit) break;
    }
    if (hit) hits.add((i, s));
  }
  return hits;
}
