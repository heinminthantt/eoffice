import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/config/app_config.dart';
import 'package:secure_document_review/core/network/dio_client.dart';
import 'package:secure_document_review/core/security/secure_storage_service.dart';
import 'package:secure_document_review/features/auth/data/auth_repository.dart';
import 'package:secure_document_review/features/documents/data/document_repository.dart';

// Batch 8 repository tests: 2FA challenge token (item 1), deterministic
// upload identity (item 2), createVersion verify-by-refetch (item 9).
// Written against a fake Dio adapter; NOT run in the audit environment
// (no Dart runtime there) — run `flutter test` on a dev machine.

class _FakeAdapter implements HttpClientAdapter {
  final Map<String, ResponseBody Function(RequestOptions)> handlers;
  final List<RequestOptions> requests = [];
  _FakeAdapter(this.handlers);

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (requestStream != null) await requestStream.drain<void>();
    requests.add(options);
    final handler = handlers['${options.method} ${options.path}'];
    if (handler == null) {
      return ResponseBody.fromString('{}', 200,
          headers: {Headers.contentTypeHeader: ['application/json']});
    }
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Map<String, dynamic> body, int status) =>
    ResponseBody.fromString(jsonEncode(body), status,
        headers: {Headers.contentTypeHeader: ['application/json']});

Map<String, dynamic> _docJson(String publicId, {int versions = 1}) => {
      'public_id': publicId,
      'title': 'Doc $publicId',
      'status': 'DRAFT',
      'current_version_id': versions,
      'versions': [
        for (var i = 1; i <= versions; i++)
          {'id': i, 'version_number': i, 'original_filename': 'f$i.pdf'},
      ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  DioClient makeClient(_FakeAdapter adapter) {
    final client =
        DioClient(config: AppConfig.dev, storage: SecureStorageService());
    client.dio.httpClientAdapter = adapter;
    return client;
  }

  group('2FA challenge token', () {
    test('login stores challenge_token, verify posts it (no user_id)',
        () async {
      late RequestOptions verifyReq;
      final adapter = _FakeAdapter({
        'GET /login': (_) => ResponseBody.fromString('<html></html>', 200),
        'GET /sanctum/csrf-cookie': (_) => ResponseBody.fromString('', 204),
        'POST /login': (_) => _json(
            {'two_factor_required': true, 'challenge_token': 'tok-abc'}, 200),
        'POST /2fa/verify': (o) {
          verifyReq = o;
          return _json({'ok': true}, 200);
        },
      });
      final repo =
          AuthRepository(makeClient(adapter), SecureStorageService());

      final result = await repo.login(email: 'a@b.c', password: 'pw');
      expect(result, 'two_factor');
      expect(repo.pendingTwoFactorChallengeToken, 'tok-abc');

      final ok = await repo.verifyTwoFactor(
          challengeToken: 'tok-abc', code: '123456');
      expect(ok, isTrue);
      final data = verifyReq.data as Map;
      expect(data['challenge_token'], 'tok-abc');
      expect(data['code'], '123456');
      expect(data.containsKey('user_id'), isFalse);
      expect(repo.pendingTwoFactorChallengeToken, isNull);
    });

    test('login against an old backend (user_id only) fails readably',
        () async {
      final adapter = _FakeAdapter({
        'GET /login': (_) => ResponseBody.fromString('<html></html>', 200),
        'GET /sanctum/csrf-cookie': (_) => ResponseBody.fromString('', 204),
        'POST /login': (_) =>
            _json({'two_factor_required': true, 'user_id': 7}, 200),
      });
      final repo =
          AuthRepository(makeClient(adapter), SecureStorageService());
      await expectLater(
        repo.login(email: 'a@b.c', password: 'pw'),
        throwsA(predicate(
            (e) => e.toString().contains('server update'))),
      );
    });
  });

  group('upload identity', () {
    test('upload returns the document named by the redirect Location, '
        'never list().first', () async {
      final adapter = _FakeAdapter({
        'POST /documents': (_) => ResponseBody.fromString('', 302, headers: {
              Headers.contentTypeHeader: ['text/html'],
              'location': ['http://10.0.2.2:8000/documents/abc123'],
            }),
        'GET /documents/abc123': (_) =>
            _json({'props': {'document': _docJson('abc123')}}, 200),
        // If upload regressed to list().first it would return this one.
        'GET /documents': (_) => _json({
              'props': {
                'documents': {
                  'data': [_docJson('zzz999')],
                  'total': 1,
                  'current_page': 1,
                  'last_page': 1,
                }
              }
            }, 200),
      });
      final repo = DocumentRepository(makeClient(adapter));
      final tmp = await File(
              '${Directory.systemTemp.path}/batch8_upload_test.pdf')
          .writeAsBytes('%PDF-1.4 test'.codeUnits);
      final doc =
          await repo.upload(title: 'T', categoryId: '1', pdfFile: tmp);
      expect(doc.publicId, 'abc123');
    });
  });

  group('createVersion verification', () {
    test('a back()->withErrors 302 with no new version throws', () async {
      var versionCount = 1;
      final adapter = _FakeAdapter({
        'GET /documents/abc123': (_) => _json(
            {'props': {'document': _docJson('abc123', versions: versionCount)}},
            200),
        'POST /documents/abc123/version': (_) =>
            ResponseBody.fromString('', 302, headers: {
              Headers.contentTypeHeader: ['text/html'],
              'location': ['http://10.0.2.2:8000/documents/abc123'],
            }),
      });
      final repo = DocumentRepository(makeClient(adapter));
      final tmp = await File(
              '${Directory.systemTemp.path}/batch8_version_test.pdf')
          .writeAsBytes('%PDF-1.4 test'.codeUnits);
      await expectLater(
          repo.createVersion('abc123', tmp), throwsA(isA<Exception>()));
      versionCount = 2; // silence: state intentionally unchanged above
    });

    test('a new version appearing passes', () async {
      var versionCount = 1;
      final adapter = _FakeAdapter({
        'GET /documents/abc123': (_) => _json(
            {'props': {'document': _docJson('abc123', versions: versionCount)}},
            200),
        'POST /documents/abc123/version': (_) {
          versionCount = 2;
          return ResponseBody.fromString('', 302, headers: {
            Headers.contentTypeHeader: ['text/html'],
            'location': ['http://10.0.2.2:8000/documents/abc123'],
          });
        },
      });
      final repo = DocumentRepository(makeClient(adapter));
      final tmp = await File(
              '${Directory.systemTemp.path}/batch8_version_test2.pdf')
          .writeAsBytes('%PDF-1.4 test'.codeUnits);
      await repo.createVersion('abc123', tmp); // must not throw
    });
  });
}
