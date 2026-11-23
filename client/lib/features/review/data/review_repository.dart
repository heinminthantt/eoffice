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
      throw Exception(res.data['message'] ?? 'Review failed (${res.statusCode})');
    }
  }

  Future<List<AnnotationStroke>> fetchAnnotations(String publicId) async {
    final res = await client.get('/api/documents/$publicId/annotations');
    final list = (res.data as List?) ?? [];
    return list.map((e) => AnnotationStroke.fromJson(e as Map<String, dynamic>)).toList();
  }
}
