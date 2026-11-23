import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';

bool isValidPdfHeader(Uint8List bytes) {
  if (bytes.length < 5) return false;
  return bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46 && bytes[4] == 0x2D;
}

void main() {
  test('valid header', () {
    expect(isValidPdfHeader(Uint8List.fromList('%PDF-1.4'.codeUnits)), isTrue);
  });
  test('invalid header', () {
    expect(isValidPdfHeader(Uint8List.fromList('<?php'.codeUnits)), isFalse);
  });
}
