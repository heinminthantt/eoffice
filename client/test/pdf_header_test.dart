import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';
import 'package:secure_document_review/core/security/encryption_service.dart';

// Tests the PRODUCTION PdfByteInspector.isValidPdfHeader (this file used to
// re-implement the function locally, so the production check could break
// without any test failing).
void main() {
  test('valid header', () {
    expect(PdfByteInspector.isValidPdfHeader(Uint8List.fromList('%PDF-1.4'.codeUnits)), isTrue);
  });
  test('invalid header', () {
    expect(PdfByteInspector.isValidPdfHeader(Uint8List.fromList('<?php'.codeUnits)), isFalse);
  });
  test('too short', () {
    expect(PdfByteInspector.isValidPdfHeader(Uint8List.fromList('%PD'.codeUnits)), isFalse);
  });
}
