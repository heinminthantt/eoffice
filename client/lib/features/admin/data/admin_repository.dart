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
  Future<void> createCategory(Map<String,dynamic> payload) async => client.post('/admin/categories', data: payload);
  Future<void> updateCategory(String id, Map<String,dynamic> payload) async => client.post('/admin/categories/$id', data: payload);
  Future<void> deleteCategory(String id) async => client.dio.delete('/admin/categories/$id');

  Future<List<Map<String,dynamic>>> departments() async {
    final res = await client.get('/admin/departments');
    final props = DioClient.props(res);
    final direct = govMetaList(props['departments']);
    if (direct.isNotEmpty) return direct;
    return govMetaList(props);
  }
  Future<void> createDepartment(Map<String,dynamic> p) async => client.post('/admin/departments', data: p);
  Future<void> updateDepartment(String id, Map<String,dynamic> p) async => client.post('/admin/departments/$id', data: p);
  Future<void> deleteDepartment(String id) async => client.dio.delete('/admin/departments/$id');

  Future<void> markAllNotificationsRead() async => client.post('/notifications/read-all');
  Future<void> trashDoc(String publicId) async => client.post('/documents/$publicId/trash');

  /// Users & access: one payload with `users` + `departments`.
  /// Pass search/role/is_active for server-side filtering (JSON paginator or Inertia list).
  Future<Map<String, dynamic>> users({String? search, String? role, bool? isActive}) async {
    final res = await client.get('/admin/users', query: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (role != null && role.isNotEmpty) 'role': role,
      if (isActive != null) 'is_active': isActive ? '1' : '0',
    });
    final props = DioClient.props(res);
    // JSON paginator envelope {data:[...]} has no `users` key — normalize it
    // so the users screen works identically over Inertia and JSON.
    if (props['users'] == null && props['data'] is List) {
      return {...props, 'users': props['data']};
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
          : 'Server refused (HTTP $code). Is the backend rebuilt with latest code?';
      throw Exception(msg);
    }
    final d = res.data;
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<void> revokeVpnDevice(String deviceId) async {
    await client.dio.delete('/admin/vpn-devices/$deviceId');
  }

  static void _throwIfUnprocessable(dynamic res, String fallback) {
    final code = res?.statusCode as int?;
    if (code == 422) {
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
      throw Exception((msg != null && msg.isNotEmpty) ? msg : fallback);
    }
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
    await client.post('/admin/broadcast', data: form);
  }
}
