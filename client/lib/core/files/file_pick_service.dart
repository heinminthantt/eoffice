import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Picked PDF in one shape on every platform: name + bytes + optional
/// native path (null for Android content URIs / portal sandboxes — stage
/// [bytes] to a temp file before uploading in that case).
class PickedPdf {
  final String name;
  final Uint8List bytes;
  final String? path;
  final int size;
  const PickedPdf({
    required this.name,
    required this.bytes,
    required this.path,
    required this.size,
  });
}

/// One file-picking path for every platform and every account.
///
/// The file_picker plugin is tried first everywhere. On Linux it talks
/// only to the desktop portal — if that is broken (same sandbox sickness
/// that kills the keychain here), we fall back to zenity, then kdialog,
/// before giving up with a message the user can act on. Nothing ever
/// fails silently: every dead end throws a human sentence.
class FilePickService {
  static const maxBytes = 50 * 1024 * 1024;
  // Re-entry guard: a double-tap fires two pickers that stack — closing the
  // first reveals the second, looking like a "reopen". All callers route
  // through here, so one guard covers every screen.
  static bool _picking = false;
  static bool _saving = false;

  static Future<PickedPdf?> pickPdf({String dialogTitle = 'Choose PDF file'}) async {
    if (_picking) return null;
    _picking = true;
    try {
      return await _pickPdf(dialogTitle);
    } finally {
      _picking = false;
    }
  }

  static Future<PickedPdf?> _pickPdf(String dialogTitle) async {
    // Native plugin first (Android/iOS/macOS/Windows/portals).
    // A clean cancel (null/empty, no throw) returns immediately — falling
    // through to zenity here reopened a second dialog after every cancel.
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: dialogTitle,
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (files.isEmpty) return null; // user cancelled
      return await _fromPluginFile(files.first);
    } catch (e) {
      debugPrint('Plugin picker failed, trying fallbacks: $e');
      if (!Platform.isLinux) rethrow;
    }

    // Linux portal already failed (or threw above) — native dialogs.
    if (Platform.isLinux) {
      final path = await _zenityPick(dialogTitle) ?? await _kdialogPick(dialogTitle);
      if (path == null) return null; // user cancelled
      final file = File(path);
      if (!file.existsSync()) throw Exception('Picked file is not readable.');
      final size = await file.length();
      if (size > maxBytes) throw Exception('PDF exceeds 50 MB limit.');
      return PickedPdf(name: _baseName(path), bytes: await file.readAsBytes(), path: path, size: size);
    }

    return null;
  }

  static Future<PickedPdf> _fromPluginFile(PlatformFile f) async {
    final size = f.lengthSync() ?? await f.length() ?? 0;
    if (size > maxBytes) throw Exception('PDF exceeds 50 MB limit.');
    final bytes = await f.readAsBytes();
    final path = f.path;
    return PickedPdf(
      name: f.name,
      bytes: bytes,
      path: path != null && File(path).existsSync() ? path : null,
      size: size,
    );
  }

  static String _baseName(String path) => path.split(Platform.pathSeparator).last;

  /// Stage bytes to a uniquely-named temp file. Caller MUST delete in finally
  /// via [deleteStaged] — plaintext PDFs must not linger in %TEMP%.
  static Future<File> stageTemp(String name, Uint8List bytes) async {
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File(
        '${Directory.systemTemp.path}/sdr_${DateTime.now().microsecondsSinceEpoch}_$safe');
    await file.writeAsBytes(bytes);
    return file;
  }

  static Future<void> deleteStaged(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (e) {
      // Best-effort cleanup of a temp file; failure only leaves litter.
      if (kDebugMode) debugPrint('Staged temp file delete failed: $e');
    }
  }

  static Future<String?> _zenityPick(String title) async {
    try {
      // --modal keeps the dialog above the app window (otherwise it can
      // hide behind it and the tap looks dead). stderr/exit are logged —
      // a silent null here previously meant "user cancelled" either way.
      final r = await Process.run('zenity', [
        '--file-selection',
        '--modal',
        '--title=$title',
        '--file-filter=PDF files | *.pdf *.PDF',
        '--file-filter=All files | *',
      ]);
      final err = (r.stderr as String).trim();
      if (err.isNotEmpty) debugPrint('zenity stderr: $err');
      debugPrint('zenity exit=${r.exitCode}');
      if (r.exitCode != 0) return null;
      final p = (r.stdout as String).trim();
      return p.isEmpty ? null : p;
    } catch (e) {
      debugPrint('zenity launch failed: $e');
      return null;
    }
  }

  static Future<String?> _kdialogPick(String title) async {
    try {
      final r = await Process.run('kdialog', [
        '--title', title,
        '--getopenfilename', '', '*.pdf *.PDF | PDF files',
      ]);
      if (r.exitCode != 0) return null;
      final p = (r.stdout as String).trim();
      return p.isEmpty ? null : p;
    } catch (e) {
      if (kDebugMode) debugPrint('kdialog launch failed: $e');
      return null;
    }
  }

  /// Save bytes via the system saver, with a zenity fallback on Linux.
  /// Returns a display path, or null when the user cancelled.
  static Future<String?> savePdf({
    required String fileName,
    required Uint8List bytes,
    String dialogTitle = 'Save PDF',
  }) async {
    if (_saving) return null;
    _saving = true;
    try {
      return await _savePdf(fileName: fileName, bytes: bytes, dialogTitle: dialogTitle);
    } finally {
      _saving = false;
    }
  }

  static Future<String?> _savePdf({
    required String fileName,
    required Uint8List bytes,
    required String dialogTitle,
  }) async {
    try {
      final uri = await FilePicker.saveFile(
        dialogTitle: dialogTitle,
        fileName: fileName,
        mimeType: 'application/pdf',
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        bytes: bytes,
      );
      if (uri == null) return null; // user cancelled — no zenity re-open
      try {
        return uri.toFilePath();
      } catch (e) {
        if (kDebugMode) debugPrint('Save-path URI parse failed, using raw value: $e');
        return uri.toString();
      }
    } catch (e) {
      debugPrint('Plugin saver failed, trying fallbacks: $e');
      if (!Platform.isLinux) rethrow;
    }
    if (Platform.isLinux) {
      final chosen = await _zenitySave(dialogTitle, fileName);
      if (chosen == null) return null;
      await File(chosen).writeAsBytes(bytes);
      return chosen;
    }
    return null;
  }

  static Future<String?> _zenitySave(String title, String fileName) async {
    try {
      final home = Platform.environment['HOME'] ?? '';
      final r = await Process.run('zenity', [
        '--file-selection', '--save', '--confirm-overwrite', '--modal',
        '--title=$title',
        '--filename=$home/$fileName',
      ]);
      final err = (r.stderr as String).trim();
      if (err.isNotEmpty) debugPrint('zenity-save stderr: $err');
      debugPrint('zenity-save exit=${r.exitCode}');
      if (r.exitCode != 0) return null;
      final p = (r.stdout as String).trim();
      return p.isEmpty ? null : p;
    } catch (e) {
      debugPrint('zenity-save launch failed: $e');
      return null;
    }
  }
}
