import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/features/pdf_viewer/logic/annotation_controller.dart';

// Pinch zoom drives AnnotationController.setZoom, so the clamp/step math here
// is what keeps two-finger zoom inside 0.5..2.5 and the +/- buttons stepping.
void main() {
  ProviderContainer make() => ProviderContainer();

  test('setZoom clamps into range', () {
    final c = make();
    addTearDown(c.dispose);
    final n = c.read(annotationControllerProvider.notifier);
    n.setZoom(99);
    expect(c.read(annotationControllerProvider).zoom, 2.5);
    n.setZoom(-5);
    expect(c.read(annotationControllerProvider).zoom, 0.5);
    n.setZoom(1.2);
    expect(c.read(annotationControllerProvider).zoom, 1.2);
  });

  test('zoomIn/zoomOut step by 0.15 within bounds', () {
    final c = make();
    addTearDown(c.dispose);
    final n = c.read(annotationControllerProvider.notifier);
    n.zoomIn();
    expect(c.read(annotationControllerProvider).zoom, closeTo(1.15, 1e-9));
    for (var i = 0; i < 30; i++) {
      n.zoomIn();
    }
    expect(c.read(annotationControllerProvider).zoom, 2.5);
    for (var i = 0; i < 40; i++) {
      n.zoomOut();
    }
    expect(c.read(annotationControllerProvider).zoom, 0.5);
  });
}
