import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/network/dio_client.dart';

// Guards the dropdown-metadata fix: filter lists are read from the Inertia
// props envelope of GET /documents (works for both roles), not from
// GET /documents/create (403 for admins). DioClient.props must unwrap the
// envelope and return {} for non-JSON (HTML) bodies.
Response _res(dynamic data) => Response(
      data: data,
      statusCode: 200,
      requestOptions: RequestOptions(path: '/documents'),
    );

void main() {
  test('props unwraps Inertia envelope with categories/departments', () {
    final props = DioClient.props(_res({
      'component': 'Documents/Index',
      'props': {
        'documents': {'data': [], 'total': 0},
        'categories': [
          {'id': 1, 'name': 'General'}
        ],
        'departments': [
          {'id': 2, 'name': 'HR', 'code': 'HR'}
        ],
      },
    }));
    expect((props['categories'] as List).length, 1);
    expect((props['departments'] as List).length, 1);
  });

  test('props passes plain maps through', () {
    final props = DioClient.props(_res({
      'categories': [
        {'id': 1, 'name': 'General'}
      ],
    }));
    expect((props['categories'] as List).length, 1);
  });

  test('props returns empty for HTML string bodies', () {
    expect(DioClient.props(_res('<html>login</html>')), isEmpty);
  });
}
