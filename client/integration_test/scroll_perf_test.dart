import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:secure_document_review/main.dart' as app;

/// Scroll benchmark: real app + local backend, admin inbox flings.
/// Run: flutter run -d linux --profile
///   --dart-define=API_URL=http://127.0.0.1:8000
///   integration_test/scroll_perf_test.dart
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settleOn(
    WidgetTester tester,
    Finder finder, {
    Duration budget = const Duration(seconds: 60),
  }) async {
    final end = DateTime.now().add(budget);
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) break;
      await tester.pump(const Duration(milliseconds: 300));
    }
    if (finder.evaluate().isEmpty) {
      final texts = find.byType(Text).evaluate().map((e) {
        final w = e.widget as Text;
        return w.data ?? w.textSpan?.toPlainText() ?? '?';
      }).where((s) => s.isNotEmpty).take(30).toList();
      // ignore: avoid_print
      print('SCREEN_TEXTS: $texts');
    }
    expect(finder, findsWidgets, reason: 'timed out waiting for $finder');
  }

  double pct(List<double> xs, double p) {
    if (xs.isEmpty) return 0;
    final s = List<double>.of(xs)..sort();
    return s[((p * (s.length - 1)).round()).clamp(0, s.length - 1)];
  }

  double avg(List<double> xs) =>
      xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;

  testWidgets('inbox scroll frame times', (tester) async {
    await app.main();
    await tester.pump(const Duration(seconds: 2));

    await settleOn(tester, find.text('Sign in'));
    // Live desktop engine ignores test text input — drive controllers
    // directly. This harness measures scroll frames, not typing.
    tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text =
        'admin@sdr.local';
    tester.widget<TextField>(find.byType(TextField).at(1)).controller?.text =
        'SecureAdmin2026!';
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Sign in'));
    await tester.pump(const Duration(milliseconds: 500));

    await settleOn(tester, find.text('Inbox'),
        budget: const Duration(seconds: 90));
    await tester.pump(const Duration(seconds: 3));

    final scrollable = find.byType(CustomScrollView).first;
    expect(scrollable, findsOneWidget);

    await binding.traceAction(() async {
      for (var i = 0; i < 6; i++) {
        await tester.fling(scrollable, const Offset(0, -500), 2500);
        await tester.pump(const Duration(seconds: 1));
      }
      for (var i = 0; i < 6; i++) {
        await tester.fling(scrollable, const Offset(0, 500), 2500);
        await tester.pump(const Duration(seconds: 1));
      }
    }, reportKey: 'scroll');

    final raw = binding.reportData?['scroll'] as Map<String, dynamic>?;
    expect(raw, isNotNull, reason: 'no timeline captured');
    final events = (raw!['traceEvents'] as List).whereType<Map>().toList();

    // Build: framework 'Frame' complete events (dur in microseconds).
    final builds = <double>[];
    // Raster: engine draw events.
    final rasters = <double>[];
    for (final e in events) {
      final name = e['name']?.toString() ?? '';
      final dur = (e['dur'] as num?)?.toDouble();
      if (dur == null) continue;
      if (name == 'Frame') builds.add(dur / 1000.0);
      if (name == 'GPURasterizer::Draw') rasters.add(dur / 1000.0);
    }

    final missed =
        builds.where((d) => d > 16.6).length + rasters.where((d) => d > 16.6).length;
    final totalFrames = builds.length + rasters.length;
    final overFraction = totalFrames == 0 ? 0.0 : missed / totalFrames;
    // ignore: avoid_print
    print('PERF_JSON: frames=${builds.length} '
        'avgBuild=${avg(builds).toStringAsFixed(2)}ms '
        'p90Build=${pct(builds, 0.9).toStringAsFixed(2)}ms '
        'p99Build=${pct(builds, 0.99).toStringAsFixed(2)}ms '
        'avgRaster=${avg(rasters).toStringAsFixed(2)}ms '
        'p90Raster=${pct(rasters, 0.9).toStringAsFixed(2)}ms '
        'p99Raster=${pct(rasters, 0.99).toStringAsFixed(2)}ms '
        'overBudget=$missed');

    // Frame budget (spec Phase 1): under 5% of sampled build+raster events
    // may exceed the 16.6ms frame deadline during scripted inbox flings.
    expect(totalFrames, greaterThan(0), reason: 'no frames were sampled');
    expect(overFraction, lessThan(0.05),
        reason: 'frame budget exceeded: ${(overFraction * 100).toStringAsFixed(1)}% '
            'of frames over 16.6ms (budget 5%)');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
