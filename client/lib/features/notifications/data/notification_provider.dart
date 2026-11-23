import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/providers.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/gov_theme.dart';

class NotificationItem {
  final String publicId;
  final String title, message;
  final bool isRead;
  final DateTime createdAt;
  final String? documentPublicId;

  NotificationItem({
    required this.publicId,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
    this.documentPublicId,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> j) {
    final doc = j['document'];
    return NotificationItem(
      publicId: (j['public_id'] ?? j['id'] ?? '').toString(),
      title: j['title'] as String? ?? '',
      message: j['message'] as String? ?? '',
      isRead: !govIsUnread(j),
      createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ?? DateTime.now(),
      documentPublicId: doc is Map ? doc['public_id']?.toString() : null,
    );
  }
}

/// Raw Inertia props for GET /notifications, fetched once.
/// Both the list and the badge derive from this — one request.
final notifPropsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final dio = ref.watch(dioClientProvider);
  final res = await dio.get('/notifications');
  return DioClient.props(res);
});

/// Latest 15 notifications, newest first — the single source of truth for
/// both the Alerts list and the tab badge count.
final notifProvider = FutureProvider<List<NotificationItem>>((ref) async {
  final props = await ref.watch(notifPropsProvider.future);
  final nRaw = props['notifications'];
  final List<dynamic> list = nRaw is List
      ? nRaw
      : govAsList(govAsMap(nRaw)['data']).isNotEmpty
          ? govAsList(govAsMap(nRaw)['data'])
          : govAsList(props['data']);
  return list
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .map(NotificationItem.fromJson)
      .take(15)
      .toList();
});

/// Badge count prefers the backend's shared `unreadNotificationsCount`
/// (same value the dashboard banner uses) and falls back to counting the
/// rendered list — badge and list can never disagree on a good response,
/// and a list-parse drift no longer hides the badge.
final unreadCountProvider = FutureProvider<int>((ref) async {
  // ponytail: never let a slow/failed props fetch hide the list count —
  // fall through to the Alerts list the user already sees.
  try {
    final props = await ref.watch(notifPropsProvider.future);
    final shared = props['unreadNotificationsCount'];
    if (shared is num) return shared.toInt();
    if (shared is String) {
      final parsed = int.tryParse(shared);
      if (parsed != null) return parsed;
    }
  } catch (e) {
    if (kDebugMode) debugPrint('Shared unread count failed, falling back to list count: $e');
    // Fall through to list count below.
  }
  try {
    final list = await ref.watch(notifProvider.future);
    return list.where((n) => !n.isRead).length;
  } catch (e) {
    if (kDebugMode) debugPrint('Unread list count failed: $e');
    return 0;
  }
});
