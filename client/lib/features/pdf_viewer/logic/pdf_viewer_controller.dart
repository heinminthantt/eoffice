import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/pdf/pdf_engine.dart';
import '../../../core/pdf/pdfrx_engine.dart';
import '../../../core/pdf/pdf_cache_manager.dart';

class PdfViewerState {
  final bool loading;
  final String? error;
  final PdfDocumentHandle? doc;
  final int currentPage;
  final int totalPages;
  const PdfViewerState({this.loading = false, this.error, this.doc, this.currentPage = 1, this.totalPages = 0});
  PdfViewerState copyWith({bool? loading, String? error, PdfDocumentHandle? doc, int? currentPage, int? totalPages}) =>
      PdfViewerState(loading: loading ?? this.loading, error: error, doc: doc ?? this.doc, currentPage: currentPage ?? this.currentPage, totalPages: totalPages ?? this.totalPages);
}

class PdfViewerController extends Notifier<PdfViewerState> {
  late final PdfEngine _engine;
  late final PdfCacheManager _cache;
  @override
  PdfViewerState build() {
    _engine = PdfrxEngine();
    _cache = PdfCacheManager(engine: _engine);
    ref.onDispose(() { _cache.clear(); if (state.doc != null) _engine.close(state.doc!); });
    return const PdfViewerState();
  }

  Future<void> openBytes(Uint8List bytes, {String? password}) async {
    state = state.copyWith(loading: true, error: null);
    try {
      if (state.doc != null) await _engine.close(state.doc!);
      final handle = await _engine.open(bytes, password: password);
      state = state.copyWith(doc: handle, totalPages: handle.pages, currentPage: 1, loading: false);
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }

  void goTo(int page) {
    if (state.doc == null) return;
    final p = page.clamp(1, state.totalPages);
    state = state.copyWith(currentPage: p);
  }

  PdfCacheManager get cache => _cache;
  PdfEngine get engine => _engine;
}

final pdfViewerControllerProvider = NotifierProvider<PdfViewerController, PdfViewerState>(PdfViewerController.new);
