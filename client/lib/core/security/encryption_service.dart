import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart';

class EncryptionService {
  static Key deriveKey(String token, String salt) {
    // ponytail: iterative SHA-256, not PBKDF2 — migrate to cryptography pkg when rotation allows.
    List<int> key = utf8.encode(token + salt);
    for (var i = 0; i < 100000; i++) {
      key = sha256.convert(key).bytes;
    }
    return Key(Uint8List.fromList(key.sublist(0, 32)));
  }

  static Uint8List encryptBytes(Uint8List plain, Key key) {
    final iv = IV.fromSecureRandom(12);
    final encrypter = Encrypter(AES(key, mode: AESMode.gcm));
    final enc = encrypter.encryptBytes(plain, iv: iv);
    // store: iv (12) + ciphertext
    return Uint8List.fromList(iv.bytes + enc.bytes);
  }

  static Uint8List decryptBytes(Uint8List encrypted, Key key) {
    if (encrypted.length < 12) {
      throw const FormatException('Corrupted encrypted data: payload shorter than 12-byte IV');
    }
    final iv = IV(Uint8List.fromList(encrypted.sublist(0, 12)));
    final ct = Encrypted(Uint8List.fromList(encrypted.sublist(12)));
    final encrypter = Encrypter(AES(key, mode: AESMode.gcm));
    return Uint8List.fromList(encrypter.decryptBytes(ct, iv: iv));
  }

  /// Validate PDF header + trailer off main thread if needed
  static bool isValidPdfHeader(Uint8List bytes) {
    if (bytes.length < 5) return false;
    return bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46 && bytes[4] == 0x2D;
  }

  /// One-line description of unexpected (non-PDF) download bytes so the
  /// error names the real cause (e.g. a 302 login page or 409 empty body)
  /// instead of just "bad header".
  static String describeBytes(Uint8List bytes, {int? status, String? contentType, String? location}) {
    final preview = utf8
        .decode(bytes.take(200).toList(), allowMalformed: true)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final short = preview.length > 160 ? '${preview.substring(0, 160)}…' : preview;
    return 'expected PDF but got HTTP ${status ?? '?'}'
        '${contentType != null ? ' ($contentType)' : ''}'
        '${location != null ? ' -> $location' : ''}, '
        '${bytes.length} bytes: "$short"';
  }
}
