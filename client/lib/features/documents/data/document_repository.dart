import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:path/path.dart' show basename;
import 'package:crypto/crypto.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/security/encryption_service.dart';
import '../../../core/theme/gov_theme.dart' show govMetaList;
import 'document_model.dart';

class PaginatedDocs {
  final List<DocumentModel> data;
  final int total;
  final int currentPage;
  final int lastPage;
  final String? nextPageUrl;
  final String? prevPageUrl;
  PaginatedDocs({required this.data, required this.total, required this.currentPage, required this.lastPage, this.nextPageUrl, this.prevPageUrl});
}

class DocumentRepository {
  final DioClient client;
  DocumentRepository(this.client);

  Future<PaginatedDocs> listPaginated({String? search, String? status, String? categoryId, String? departmentId, int page = 1}) async {
    final res = await client.get('/documents', query: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (status != null && status.isNotEmpty) 'status': status,
      if (categoryId != null && categoryId.isNotEmpty) 'category_id': categoryId,
      if (departmentId != null && departmentId.isNotEmpty) 'department_id': departmentId,
      'page': page,
    },);
    final paginator = DioClient.props(res)['documents'] ?? DioClient.props(res);
    final list = (paginator['data'] as List? ?? []);
    final data = list.map((e) => DocumentModel.fromJson(e as Map<String, dynamic>)).toList();
    return PaginatedDocs(
      data: data,
      total: (paginator['total'] as num?)?.toInt() ?? data.length,
      currentPage: (paginator['current_page'] as num?)?.toInt() ?? page,
      lastPage: (paginator['last_page'] as num?)?.toInt() ?? 1,
      nextPageUrl: paginator['next_page_url'] as String?,
      prevPageUrl: paginator['prev_page_url'] as String?,
    );
  }

  Future<List<DocumentModel>> list({String? search, String? status, int page = 1}) async {
    final p = await listPaginated(search: search, status: status, page: page);
    return p.data;
  }

  Future<DocumentModel> detail(String publicId) async {
    final res = await client.get('/documents/$publicId');
    final doc = DioClient.props(res)['document'] ?? DioClient.props(res);
    return DocumentModel.fromJson(doc as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> detailRaw(String publicId) async {
    final res = await client.get('/documents/$publicId');
    return (DioClient.props(res)['document'] ?? DioClient.props(res)) as Map<String, dynamic>;
  }

  Future<Uint8List> downloadOriginal(String publicId, String versionId, {String? expectedSha256}) async {
    final bytes = await client.getBytes('/documents/$publicId/versions/$versionId/view');
    if (!EncryptionService.isValidPdfHeader(bytes)) {
      throw Exception(EncryptionService.describeBytes(bytes));
    }
    if (expectedSha256 != null) {
      final actual = sha256.convert(bytes).toString();
      if (actual.toLowerCase() != expectedSha256.toLowerCase()) {
        throw Exception('PDF integrity check failed (hash mismatch)');
      }
    }
    return bytes;
  }

  Future<Uint8List> downloadReviewed(String publicId) async {
    final bytes = await client.getBytes('/documents/$publicId/reviewed/view');
    if (!EncryptionService.isValidPdfHeader(bytes)) {
      // The backend 404s with a JSON message while the reviewed PDF is still
      // being flattened (async job) — surface that instead of byte soup.
      throw Exception(_downloadErrorMessage(bytes));
    }
    return bytes;
  }

  /// Human message for a non-PDF download body: prefer the server's JSON
  /// `message` (e.g. "Reviewed PDF not available yet"), else byte preview.
  static String _downloadErrorMessage(Uint8List bytes) {
    try {
      final text = utf8.decode(bytes.take(500).toList(), allowMalformed: true).trim();
      if (text.startsWith('{')) {
        final m = jsonDecode(text);
        if (m is Map && m['message'] is String && (m['message'] as String).isNotEmpty) {
          return m['message'] as String;
        }
      }
    } catch (_) {}
    return EncryptionService.describeBytes(bytes);
  }

  /// Department is forced server-side to the uploader's own (their admin
  /// reviews it) — never sent, so a stale client can't misroute documents.
  Future<DocumentModel> upload({required String title, required String categoryId, required File pdfFile}) async {
    final bytes = await pdfFile.readAsBytes();
    if (!EncryptionService.isValidPdfHeader(bytes)) throw Exception('Invalid PDF');
    if (bytes.length > 50 * 1024 * 1024) throw Exception('PDF exceeds 50 MB');
    final form = FormData.fromMap({
      'title': title,
      'category_id': categoryId,
      'pdf_file': await MultipartFile.fromFile(pdfFile.path, filename: basename(pdfFile.path)),
    });
    final res = await client.post('/documents', data: form);
    if (res.statusCode != null && res.statusCode! >= 300 && res.statusCode! < 400) {
      final list = await this.list();
      return list.first;
    }
    final doc = DioClient.props(res)['document'] ?? DioClient.props(res);
    if (doc is Map) return DocumentModel.fromJson(doc as Map<String, dynamic>);
    return (await list()).first;
  }

  Future<DocumentModel> update(String publicId, {String? title, String? categoryId, File? pdfFile}) async {
    final map = <String, dynamic>{};
    if (title != null) map['title'] = title;
    if (categoryId != null) map['category_id'] = categoryId;
    if (pdfFile != null) {
      map['pdf_file'] = await MultipartFile.fromFile(pdfFile.path, filename: basename(pdfFile.path));
    }
    final form = FormData.fromMap(map);
    final res = await client.post('/documents/$publicId', data: form);
    final doc = DioClient.props(res)['document'] ?? DioClient.props(res);
    if (doc is Map) return DocumentModel.fromJson(doc as Map<String, dynamic>);
    return detail(publicId);
  }

  Future<void> submit(String publicId) async {
    // Dio lets 3xx/4xx through without throwing (validateStatus < 500), so a
    // rejected submit (scan still pending, no admin assigned, 403/419) used to
    // look like success: "submitted" snackbar, doc still DRAFT, "nothing happens".
    final res = await client.post('/documents/$publicId/submit');
    final code = res.statusCode ?? 0;
    if (code >= 400) throw Exception(_actionErrorMessage(res,
        'Submit failed (HTTP $code). Please try again.'));
    // POST redirects aren't followed: a 3xx here is usually back()->withErrors
    // (not ready / no admin). Confirm the status actually flipped.
    final doc = await detail(publicId);
    if (doc.status == 'DRAFT') {
      throw Exception(_actionErrorMessage(res,
          'Submit was rejected: the security scan may still be running '
          '(wait about a minute and retry) or no admin is assigned to your '
          'department yet.'));
    }
  }

  /// First server message from an Inertia/JSON error body, else [fallback].
  static String _actionErrorMessage(Response res, String fallback) {
    try {
      final props = DioClient.props(res);
      final m = props['message'];
      if (m is String && m.isNotEmpty) return m;
      final errs = props['errors'];
      if (errs is Map && errs.isNotEmpty) {
        final v = errs.values.first;
        if (v is List && v.isNotEmpty && v.first is String) {
          return v.first as String;
        }
        if (v is String && v.isNotEmpty) return v;
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> createVersion(String publicId, File pdfFile) async {
    final form = FormData.fromMap({'pdf_file': await MultipartFile.fromFile(pdfFile.path, filename: basename(pdfFile.path))});
    await client.post('/documents/$publicId/version', data: form);
  }

  Future<void> trash(String publicId) async => client.post('/documents/$publicId/trash');
  Future<void> restore(String publicId) async => client.post('/documents/$publicId/restore');
  Future<void> forceDelete(String publicId) async => client.dio.delete('/documents/$publicId/force');

  Future<List<Map<String, dynamic>>> annotations(String publicId) async {
    final res = await client.get('/api/documents/$publicId/annotations');
    final list = res.data as List? ?? [];
    return list.cast<Map<String, dynamic>>();
  }

  /// Filter metadata for both roles: ONE lightweight `GET /documents/meta`
  /// call (categories + departments together), cached on this repository
  /// instance. This replaces the old waterfall of up to ~7 full
  /// `GET /documents` paginated payloads (plus /documents/create and
  /// /admin/* fallbacks) that were fetched just to fill two dropdowns.
  ({List<Map<String, dynamic>> categories, List<Map<String, dynamic>> departments})? _metaCache;
  Future<({List<Map<String, dynamic>> categories, List<Map<String, dynamic>> departments})>? _metaInFlight;

  Future<({List<Map<String, dynamic>> categories, List<Map<String, dynamic>> departments})> _meta() {
    final cached = _metaCache;
    if (cached != null) return Future.value(cached);
    return _metaInFlight ??= _fetchMeta();
  }

  Future<({List<Map<String, dynamic>> categories, List<Map<String, dynamic>> departments})> _fetchMeta() async {
    try {
      final res = await client.get('/documents/meta');
      final props = DioClient.props(res);
      final parsed = (
        categories: govMetaList(props['categories']),
        departments: govMetaList(props['departments']),
      );
      // Only cache a non-empty answer: an empty one usually means an older
      // backend without the endpoint, where the legacy fallbacks apply.
      if (parsed.categories.isNotEmpty || parsed.departments.isNotEmpty) {
        _metaCache = parsed;
      }
      return parsed;
    } finally {
      _metaInFlight = null;
    }
  }

  Future<({List<Map<String, dynamic>> categories, List<Map<String, dynamic>> departments})> filterMeta() async {
    try {
      final meta = await _meta();
      if (meta.categories.isNotEmpty || meta.departments.isNotEmpty) {
        return meta;
      }
    } catch (_) {}
    // Fallbacks for older backends / partial responses.
    return (
      categories: await categories(),
      departments: await departments(),
    );
  }

  Future<List<Map<String, dynamic>>> categories() async {
    try {
      final meta = await _meta();
      if (meta.categories.isNotEmpty) return meta.categories;
    } catch (_) {}
    for (final path in ['/documents', '/documents/create', '/admin/categories']) {
      try {
        final res = await client.get(path, query: {'page': 1});
        final props = DioClient.props(res);
        // Per-key read keeps working when both lists share one payload.
        final cats = govMetaList(props['categories']);
        if (cats.isNotEmpty) return cats;
        // Whole-props unwrap is admin-path only: on /documents it could
        // return the *other* list (departments) for a categories query.
        if (path.startsWith('/admin')) {
          final any = govMetaList(props);
          if (any.isNotEmpty) return any;
        }
      } catch (_) {}
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> departments() async {
    try {
      final meta = await _meta();
      if (meta.departments.isNotEmpty) return meta.departments;
    } catch (_) {}
    for (final path in ['/documents', '/documents/create', '/admin/departments']) {
      try {
        final res = await client.get(path, query: {'page': 1});
        final props = DioClient.props(res);
        final depts = govMetaList(props['departments']);
        if (depts.isNotEmpty) return depts;
        if (path.startsWith('/admin')) {
          final any = govMetaList(props);
          if (any.isNotEmpty) return any;
        }
      } catch (_) {}
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> departments() async {
    for (final path in ['/documents', '/documents/create', '/admin/departments']) {
      try {
        final res = await client.get(path, query: {'page': 1});
        final props = DioClient.props(res);
        final depts = govMetaList(props['departments']);
        if (depts.isNotEmpty) return depts;
        if (path.startsWith('/admin')) {
          final any = govMetaList(props);
          if (any.isNotEmpty) return any;
        }
      } catch (_) {}
    }
    return [];
  }
}
