import 'dart:convert';
import 'dart:typed_data';

/// Helpers for inspecting downloaded PDF bytes.
///
/// This file used to be `EncryptionService`: an iterative-SHA-256 KDF plus
/// AES-GCM helpers that had NO callers anywhere in the app (downloaded PDFs
/// are never encrypted at rest by the client). The dead crypto was removed
/// in Batch 8 along with the `encrypt` package dependency; what remains is
/// the part that is actually used — validating and describing PDF bytes.
///
/// The class is renamed honestly to [PdfByteInspector]. The old name stays
/// as a typedef alias so existing call sites (and tests written against
/// `EncryptionService.isValidPdfHeader`) keep compiling; new code should
/// use [PdfByteInspector].
class PdfByteInspector {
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

/// Backwards-compatible alias for the pre-rename name. Do not use in new
/// code; this class does not encrypt anything.
typedef EncryptionService = PdfByteInspector;
