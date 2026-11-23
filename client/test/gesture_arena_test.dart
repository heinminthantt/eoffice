import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Regression probes for the PDF viewer gesture design:
// - drawing tools lock the parent list (NeverScrollable) so vertical strokes
//   must reach the page canvas onPan instead of scrolling;
// - the zoomed-page pan rail is OverflowBox-based (a locked horizontal
//   Scrollable eats horizontal strokes in the arena — this test guards that).
void main() {
  testWidgets('locked vertical list yields drags to child pan', (t) async {
    var pans = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: 800,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (_) => pans++,
                child: const ColoredBox(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    ));
    await t.drag(find.byType(GestureDetector), const Offset(0, -200));
    await t.pump();
    expect(pans, greaterThan(0));
  });

  testWidgets('overflow pan rail yields drags to child pan', (t) async {
    var pans = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            height: 300,
            child: ClipRect(
              child: OverflowBox(
                maxWidth: 600,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 600,
                  height: 300,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (_) => pans++,
                    child: const ColoredBox(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await t.drag(find.byType(GestureDetector), const Offset(-200, 0));
    await t.pump();
    expect(pans, greaterThan(0));
  });

  testWidgets('scrollable list still scrolls without child pan handlers',
      (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          children: List.generate(
            10,
            (i) => SizedBox(height: 300, child: Center(child: Text('i$i'))),
          ),
        ),
      ),
    ));
    final before = t.getTopLeft(find.text('i1')).dy;
    await t.drag(find.byType(ListView), const Offset(0, -200));
    await t.pump();
    expect(t.getTopLeft(find.text('i1')).dy, lessThan(before));
  });
}
