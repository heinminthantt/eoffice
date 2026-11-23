import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/theme/gov_theme.dart';
import 'package:secure_document_review/features/pdf_viewer/presentation/widgets/pdf_page_view.dart';

// Guards the Samsung red-screen crash:
// "ref.listen can only be used within the build method" — the page must build
// (and settle incl. debounce timers) with zero FlutterError, even before any
// document is opened. Pumped inside a ListView like the real viewer, where
// height constraints are unbounded (an OverflowBox with fit:max collapses to
// infinite height there and blanks every page in release builds).
void main() {
  testWidgets('PdfPageView builds clean with no document loaded', (t) async {
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          // Same theme as the real app: GovTheme registers the GovTokens
          // extension that PdfPageView reads via context.gov.
          theme: GovTheme.lightTheme,
          home: Scaffold(
            body: ListView(
              children: const [
                PdfPageView(pageNumber: 1, editable: false),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(t.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
