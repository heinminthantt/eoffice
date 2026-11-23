import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/di/providers.dart';
import 'package:secure_document_review/core/theme/gov_theme.dart';
import 'package:secure_document_review/l10n/app_localizations.dart';
import 'package:secure_document_review/features/notifications/data/notification_provider.dart';
import 'package:secure_document_review/shared/layouts/authenticated_layout.dart';

NotificationItem _item({required String id, required bool read}) => NotificationItem(
      publicId: id,
      title: 'T $id',
      message: 'M $id',
      isRead: read,
      createdAt: DateTime.utc(2026, 1, 1),
    );

void main() {
  test('govIsUnread tolerates bool/int/string/missing flags', () {
    expect(govIsUnread({'is_read': false}), isTrue);
    expect(govIsUnread({'is_read': true}), isFalse);
    expect(govIsUnread({'is_read': 0}), isTrue);
    expect(govIsUnread({'is_read': 1}), isFalse);
    expect(govIsUnread({'is_read': '0'}), isTrue);
    expect(govIsUnread({'is_read': '1'}), isFalse);
    expect(govIsUnread({'read_at': null}), isTrue);
    expect(govIsUnread({'read_at': '2026-01-01T00:00:00Z'}), isFalse);
  });

  test('badge count derives from the same list the Alerts tab renders', () async {
    final container = ProviderContainer(
      overrides: [
        // No shared count -> badge must fall back to counting the list.
        notifPropsProvider.overrideWith((ref) async => <String, dynamic>{}),
        notifProvider.overrideWith((ref) async => [
              _item(id: 'a', read: false),
              _item(id: 'b', read: false),
              _item(id: 'c', read: false),
              _item(id: 'd', read: true),
            ]),
      ],
    );
    addTearDown(container.dispose);
    expect(await container.read(unreadCountProvider.future), 3);
  });

  testWidgets('Alerts bell shows red count badge when unread exist', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          roleProvider.overrideWith((ref) async => 'uploader'),
          userNameProvider.overrideWith((ref) async => 'Test User'),
          // Shared count avoids any network in widget tests.
          notifPropsProvider.overrideWith((ref) async => <String, dynamic>{'unreadNotificationsCount': 3}),
          notifProvider.overrideWith((ref) async => [
                _item(id: 'a', read: false),
                _item(id: 'b', read: false),
                _item(id: 'c', read: false),
              ]),
        ],
        child: MaterialApp(
          // Same theme as the real app: GovTheme registers the GovTokens
          // extension that AuthenticatedLayout reads via context.gov.
          theme: GovTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AuthenticatedLayout(currentPath: '/', child: SizedBox()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // A visible badge pill with the unread count rides one of the tab icons.
    final badges = tester
        .widgetList<Badge>(find.byType(Badge))
        .where((b) => b.isLabelVisible == true)
        .toList();
    expect(badges, isNotEmpty, reason: 'no visible Badge found on any tab icon');
    expect(find.text('3'), findsOneWidget);
  });
}
