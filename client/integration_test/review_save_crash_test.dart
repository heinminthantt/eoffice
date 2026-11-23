// Reproduces: red screen (`_dependents.isEmpty` assert) after saving a review.
// Drives the real flow (login -> inbox -> review viewer -> save) against a
// live backend. This is an INTEGRATION test (it used to live in test/, where
// it could hang clean CI runs): run it explicitly with a backend up on
// http://127.0.0.1:8000 and a SUBMITTED document titled
// 'WidgetTest Review Target'. Without that fixture the test skips itself.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:secure_document_review/app.dart';
import 'package:secure_document_review/core/config/app_config.dart';
import 'package:secure_document_review/core/di/providers.dart';
import 'package:secure_document_review/core/pdf/pdf_engine.dart';
import 'package:secure_document_review/core/security/secure_storage_service.dart';
import 'package:secure_document_review/features/pdf_viewer/logic/annotation_controller.dart';

class _FakeStorage extends SecureStorageService {
  final map = <String, String?>{};
  _FakeStorage() : super(store: const FlutterSecureStorage());
  @override
  Future<void> saveToken(String v) async => map['t'] = v;
  @override
  Future<String?> readToken() async => map['t'];
  @override
  Future<void> deleteToken() async => map['t'] = null;
  @override
  Future<void> saveRole(String v) async => map['r'] = v;
  @override
  Future<String?> readRole() async => map['r'];
  @override
  Future<void> saveUserName(String v) async => map['n'] = v;
  @override
  Future<String?> readUserName() async => map['n'];
  @override
  Future<void> saveUserEmail(String v) async => map['e'] = v;
  @override
  Future<String?> readUserEmail() async => map['e'];
  @override
  Future<void> saveUserDept(String v) async => map['d'] = v;
  @override
  Future<String?> readUserDept() async => map['d'];
  @override
  Future<void> saveUserPhone(String v) async => map['p'] = v;
  @override
  Future<String?> readUserPhone() async => map['p'];
  @override
  Future<void> saveTwoFactor(bool v) async => map['2fa'] = v ? '1' : '0';
  @override
  Future<bool> readTwoFactor() async => map['2fa'] == '1';
  @override
  Future<void> saveLocale(String v) async => map['l'] = v;
  @override
  Future<String?> readLocale() async => map['l'];
  @override
  Future<void> clearAll() async => map.clear();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('save review does not red-screen', (tester) async {
    const config = AppConfig(
      env: Env.dev,
      apiBaseUrl: 'http://127.0.0.1:8000',
    );
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(config),
      secureStorageProvider.overrideWithValue(_FakeStorage()),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SecureDocApp(config: config),
      ),
    );
    // NOTE: pumpAndSettle never settles on boot (endless animation
    // somewhere) — manual pumps instead.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    debugPrint('LOGIN VISIBLE: ${find.text("Sign in").evaluate().isNotEmpty}');

    // Admin demo login.
    await tester.tap(find.textContaining('Admin'));
    await tester.pump();
    await tester.tap(find.text('Sign in'));
    // Real HTTP needs real time (tests run on a fake clock).
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 8)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    debugPrint('INBOX TARGET: ${find.text("WidgetTest Review Target").evaluate().isNotEmpty}');
    final texts2 = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((s) => s.isNotEmpty).take(25).toList();
    debugPrint('POST-LOGIN TEXTS: $texts2');
    final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((s) => s.isNotEmpty).take(20).toList();
    debugPrint('TEXTS: $texts');
    debugPrint('LOGIN ERROR: ${find.textContaining("Invalid").evaluate().isNotEmpty}');

    // Fixture gate: without the seeded target document on a live local
    // backend there is nothing meaningful to drive — skip, don't fail.
    if (find.text('WidgetTest Review Target').evaluate().isEmpty) {
      markTestSkipped(
          'Fixture missing: needs a live backend on 127.0.0.1:8000 with a '
          'SUBMITTED document titled "WidgetTest Review Target"');
      return;
    }

    // Inbox -> open the review target.
    expect(find.text('WidgetTest Review Target'), findsOneWidget);
    await tester.tap(find.text('WidgetTest Review Target'));
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 8)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    debugPrint('SAVE BTN: ${find.text("Save Review").evaluate().isNotEmpty}');

    // Inject one stroke (bypasses finger drawing) then save.
    container.read(annotationControllerProvider.notifier).addStroke(
          const AnnotationStroke(
            pageNumber: 1,
            points: [Offset(10, 10), Offset(60, 60)],
            color: '#dc2626',
            thickness: 3.0,
            type: 'pen',
          ),
        );
    await tester.pump();
    await tester.tap(find.text('Save Review'));
    // If the framework assert fires, it rethrows here.
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 8)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    // The whole point of the repro: the framework assert must NOT fire.
    expect(tester.takeException(), isNull,
        reason: 'Saving a review raised a framework exception (red screen)');
  });
}
