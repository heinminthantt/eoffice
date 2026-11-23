// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/app.dart';
import 'package:secure_document_review/core/config/app_config.dart';

void main() {
  testWidgets('App smoke test loads login screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const ProviderScope(
        child: SecureDocApp(config: AppConfig.dev),
      ),
    );
    await tester.pump();

    // Verify that the login form is present (brand header is hidden
    // on tablet widths, so assert on the always-visible form title).
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
