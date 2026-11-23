import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'pdf_engine.dart';

class PdfCacheManager {
  final PdfEngine engine;
  final int maxMemoryEntries;
  final Map<String, ui.Image> _mem = {};
  final LinkedHashMap<String, int> _lru = LinkedHashMap();
  final Map<String, Future<ui.Image>> _inFlight = {};

  PdfCacheManager({required this.engine, this.maxMemoryEntries = 10});

  String _key(String docId, int page, double scale) => '$docId:$page:${scale.toStringAsFixed(1)}';

  Future<ui.Image> getPage(PdfDocumentHandle doc, int page, {double scale = 2.0}) async {
    final k = _key(doc.id, page, scale);
    if (_mem.containsKey(k)) {
      _lru.remove(k);
      _lru[k] = DateTime.now().microsecondsSinceEpoch;
      return _mem[k]!;
    }
    if (_inFlight.containsKey(k)) return _inFlight[k]!;

    final fut = engine.renderPage(doc, page, scale: scale);
    _inFlight[k] = fut;
    try {
      final img = await fut;
      _put(k, img);
      if (page < doc.pages) {
        final nk = _key(doc.id, page + 1, scale);
        if (!_mem.containsKey(nk) && !_inFlight.containsKey(nk)) {
          final pf = engine.renderPage(doc, page + 1, scale: scale);
          _inFlight[nk] = pf;
          pf.then((nextImg) {
            // R-7: if the key was populated while this prefetch was in
            // flight, the prefetched image has no owner \u2014 dispose it
            // instead of leaking the bitmap.
            if (!_mem.containsKey(nk)) {
              _put(nk, nextImg);
            } else if (!identical(_mem[nk], nextImg)) {
              try { nextImg.dispose(); } catch (_) {}
            }
          }).catchError((e) { if (kDebugMode) debugPrint('Page prefetch failed: $e'); }).whenComplete(() => _inFlight.remove(nk));
        }
      }
      return img;
    } finally {
      _inFlight.remove(k);
    }
  }

  void _put(String k, ui.Image img) {
    // R-7: replacing an existing entry must dispose the replaced image;
    // overwriting the map slot alone leaked the old bitmap.
    final replaced = _mem[k];
    if (replaced != null && !identical(replaced, img)) {
      try { replaced.dispose(); } catch (_) {}
    }
    if (_mem.length >= maxMemoryEntries && !_mem.containsKey(k)) {
      final evict = _lru.keys.first;
      final old = _mem.remove(evict);
      _lru.remove(evict);
      try { old?.dispose(); } catch (e) { if (kDebugMode) debugPrint('Evicted page image dispose failed: $e'); }
    }
    _mem[k] = img;
    _lru[k] = DateTime.now().microsecondsSinceEpoch;
  }

  void clear() {
    for (final i in _mem.values) {
      try { i.dispose(); } catch (e) { if (kDebugMode) debugPrint('Cached page image dispose failed: $e'); }
    }
    _mem.clear();
    _lru.clear();
    _inFlight.clear();
  }
}
