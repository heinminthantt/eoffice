import '../../../core/network/dio_client.dart';
import '../../../core/pdf/pdf_engine.dart';

class ReviewRepository {
  final DioClient client;
  ReviewRepository(this.client);

  Future<void> submitReview({
    required String documentPublicId,
    required List<AnnotationStroke> annotations,
  }) async {
    final payload = {
      'annotations': annotations.map((a) => a.toJson()).toList(),
    };
    final res = await client.post('/admin/documents/$documentPublicId/review', data: payload);
    if (res.statusCode != null && res.statusCode! >= 400) {
      // res.data is dynamic: an HTML error page here used to crash the
      // error path itself with a TypeError, masking the real failure.
      String? message;
      try {
        message = DioClient.props(res)['message'] as String?;
      } catch (_) {}
      throw Exception(message ?? 'Review failed (${res.statusCode})');
    }
  }

  Future<List<AnnotationStroke>> fetchAnnotations(String publicId) async {
    final res = await client.get('/api/documents/$publicId/annotations');
    if (res.statusCode != null && res.statusCode! >= 400) {
      throw Exception('Annotations failed to load (HTTP ${res.statusCode})');
    }
    return _annotationList(res.data)
        .map((e) => AnnotationStroke.fromJson(e))
        .toList();
  }

  /// Unwrap the annotations payload without hard casts: the endpoint
  /// returns a bare JSON list, but redirect/error responses can arrive as
  /// an Inertia props envelope or a wrapped map. Anything else is a load
  /// failure the caller must surface, not an empty list.
  static List<Map<String, dynamic>> _annotationList(dynamic data) {
    dynamic raw = data;
    if (raw is Map && raw['props'] is Map) raw = raw['props'];
    if (raw is Map && raw['annotations'] is List) raw = raw['annotations'];
    if (raw is Map && raw['data'] is List) raw = raw['data'];
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    throw const FormatException('Unexpected annotations response shape');
  }
}
