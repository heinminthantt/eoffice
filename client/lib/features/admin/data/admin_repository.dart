import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path/path.dart' show basename;
import '../../../core/network/dio_client.dart';
import '../../../core/theme/gov_theme.dart' show govMetaList;

class AdminRepository {
  final DioClient client;
  AdminRepository(this.client);

  Future<Map<String,dynamic>> inbox({String? view, String? category, String? department, String? search, int? page, int? perPage}) async {
    final res = await client.get('/admin/inbox', query: {
      if(view!=null) 'view': view,
      if(category!=null && category.isNotEmpty) 'category': category,
      if(department!=null && department.isNotEmpty) 'department': department,
      if(search!=null && search.isNotEmpty) 'search': search,
      // Sending page/per_page switches the backend to its server-paginated
      // JSON mode: {data, total, page, per_page, last_page, counts, ...}.
      'page': page ?? 1,
      'per_page': perPage ?? 10,
    },);
    // Paginated JSON passes through props() unchanged (plain map).
    return DioClient.props(res);
  }

  Future<List<Map<String,dynamic>>> categories() async {
    final res = await client.get('/admin/categories');
    final props = DioClient.props(res);
    // `.cast<>()` threw away the whole list on a single odd item and
    // missed paginator / data-wrapped envelopes entirely.
    final direct = govMetaList(props['categories']);
    if (direct.isNotEmpty) return direct;
    return govMetaList(props);
  }
  Future<void> createCategory(Map<String,dynamic> payload) async =>
      _throwIfFailed(await client.post('/admin/categories', data: payload), 'Could not create category');
  Future<void> updateCategory(String id, Map<String,dynamic> payload) async =>
      _throwIfFailed(await client.post('/admin/categories/$id', data: payload), 'Could not update category');
  Future<void> deleteCategory(String id) async =>
      _throwIfFailed(await client.dio.delete('/admin/categories/$id'), 'Could not delete category');

  Future<List<Map<String,dynamic>>> departments() async {
    final res = await client.get('/admin/departments');
    final props = DioClient.props(res);
    final direct = govMetaList(props['departments']);
    if (direct.isNotEmpty) return direct;
    return govMetaList(props);
  }
  Future<void> createDepartment(Map<String,dynamic> p) async =>
      _throwIfFailed(await client.post('/admin/departments', data: p), 'Could not create department');
  Future<void> updateDepartment(String id, Map<String,dynamic> p) async =>
      _throwIfFailed(await client.post('/admin/departments/$id', data: p), 'Could not update department');
  Future<void> deleteDepartment(String id) async =>
      _throwIfFailed(await client.dio.delete('/admin/departments/$id'), 'Could not delete department');

  Future<void> markAllNotificationsRead() async =>
      _throwIfFailed(await client.post('/notifications/read-all'), 'Could not mark notifications read');
  Future<void> trashDoc(String publicId) async =>
      _throwIfFailed(await client.post('/documents/$publicId/trash'), 'Could not trash document');

  /// Users & access: one payload with `users` + `departments`.
  /// Pass search/role/is_active for server-side filtering (JSON paginator or Inertia list).
  Future<Map<String, dynamic>> users({String? search, String? role, bool? isActive}) async {
    final res = await client.get('/admin/users', query: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (role != null && role.isNotEmpty) 'role': role,
      if (isActive != null) 'is_active': isActive ? '1' : '0',
    });
    final props = DioClient.props(res);
    // Paginator envelopes ({data:[...]}, either top-level from the JSON
    // branch or nested under `users` from the Inertia branch) have no plain
    // `users` list — normalize both so the users screen works identically
    // over Inertia and JSON. `departments` (with holder) now ships in both.
    if (props['users'] == null && props['data'] is List) {
      return {...props, 'users': props['data']};
    }
    final nested = props['users'];
    if (nested is Map && nested['data'] is List) {
      return {...props, 'users': nested['data']};
    }
    return props;
  }

  Future<void> createUser(Map<String, dynamic> p) async {
    final res = await client.post('/admin/users', data: p);
    _throwIfUnprocessable(res, 'Could not create account');
  }

  Future<void> updateUser(String id, Map<String, dynamic> p) async {
    final res = await client.post('/admin/users/$id', data: p);
    _throwIfUnprocessable(res, 'Could not update account');
  }

  Future<void> toggleUserActive(String id) async {
    final res = await client.post('/admin/users/$id/toggle-active');
    _throwIfUnprocessable(res, 'Could not change status');
  }

  /// Replace one admin's department set (old admin loses access at once).
  /// Throws the server's message on 422 (e.g. department held by another
  /// admin) instead of silently looking successful.
  Future<void> syncAssignments(String id, List<dynamic> departmentIds) async {
    final res = await client.post('/admin/admins/$id/departments', data: {'department_ids': departmentIds});
    _throwIfUnprocessable(res, 'Could not save assignments');
  }

  /// VPN devices (system_admin only). issue returns client_config ONCE — display
  /// as QR/file immediately, never persist it on device.
  Future<List<Map<String, dynamic>>> vpnDevices(String userId) async {
    final res = await client.get('/admin/users/$userId/vpn-devices');
    final d = res.data;
    final list = d is Map && d['devices'] is List ? d['devices'] as List : [];
    return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> issueVpnDevice(String userId, String label) async {
    final res = await client.post('/admin/users/$userId/vpn-devices', data: {'label': label});
    _throwIfUnprocessable(res, 'Could not issue VPN key');
    final code = res.statusCode ?? 0;
    if (code != 200 && code != 201) {
      final d = res.data;
      final msg = d is Map && (d['message']?.toString().isNotEmpty ?? false)
          ? d['message'].toString()
          : 'Could not complete the request (HTTP $code). Please try again.';
      throw Exception(msg);
    }
    final d = res.data;
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<void> revokeVpnDevice(String deviceId) async {
    _throwIfFailed(await client.dio.delete('/admin/vpn-devices/$deviceId'),
        'Could not revoke VPN device');
  }

  static void _throwIfUnprocessable(dynamic res, String fallback) =>
      _throwIfFailed(res, fallback);

  /// Dio lets everything <500 through (validateStatus), so a discarded
  /// response used to report success for 403/404/419/422 alike. Throw with
  /// the server's message on any >=400. Success on these web endpoints is
  /// either 2xx JSON or a redirect back to the resource — the one redirect
  /// that is never success is to /login (session expired mid-action).
  static void _throwIfFailed(dynamic res, String fallback) {
    final code = res?.statusCode as int?;
    if (code == null) return;
    if (code >= 300 && code < 400) {
      final location = res?.headers?.value('location') ?? '';
      if (location.contains('/login')) {
        throw Exception('Session expired. Please log in again.');
      }
      return;
    }
    if (code < 400) return;
    final d = res?.data;
    String? msg;
    if (d is Map) {
      msg = d['message']?.toString();
      final errors = d['errors'];
      if ((msg == null || msg.isEmpty) && errors is Map && errors.isNotEmpty) {
        final first = (errors.values.first as List?)?.firstOrNull;
        msg = first?.toString();
      }
    }
    throw Exception((msg != null && msg.isNotEmpty) ? msg : '$fallback (HTTP $code)');
  }

  /// Share a document with department(s): FYI broadcast, read-only copies.
  Future<void> broadcast({
    required String title,
    required String categoryId,
    required List<String> departmentIds,
    required File pdfFile,
  }) async {
    final form = FormData.fromMap({
      'title': title,
      'category_id': categoryId,
      'pdf_file': await MultipartFile.fromFile(pdfFile.path, filename: basename(pdfFile.path)),
    });
    // PHP array field: repeated department_ids[] parts in one multipart body.
    for (final id in departmentIds) {
      form.fields.add(MapEntry('department_ids[]', id));
    }
    final res = await client.post('/admin/broadcast', data: form);
    _throwIfFailed(res, 'Could not share document');
    // Broadcast is the exception: failure is back()->withErrors (a redirect
    // back), success is a redirect to the admin inbox. A redirect anywhere
    // else means the share did not happen.
    final code = res.statusCode ?? 0;
    if (code >= 300 && code < 400) {
      final location = res.headers.value('location') ?? '';
      if (!location.contains('/admin/inbox')) {
        throw Exception('Share was rejected by the server. Check the file and departments and try again.');
      }
    }
  }
}
