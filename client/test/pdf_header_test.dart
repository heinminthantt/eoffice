import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/security/encryption_service.dart';

// Tests the PRODUCTION header check (it gates every PDF download). A local
// re-implementation here previously meant the real function could break
// without any test failing.
void main() {
  test('valid header', () {
    expect(
      EncryptionService.isValidPdfHeader(Uint8List.fromList('%PDF-1.4'.codeUnits)),
      isTrue,
    );
  });
  test('invalid header', () {
    expect(
      EncryptionService.isValidPdfHeader(Uint8List.fromList('<?php'.codeUnits)),
      isFalse,
    );
  });
  test('too short', () {
    expect(
      EncryptionService.isValidPdfHeader(Uint8List.fromList('%PD'.codeUnits)),
      isFalse,
    );
  });
}
