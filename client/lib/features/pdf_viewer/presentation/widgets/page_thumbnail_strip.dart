import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../../core/pdf/pdf_cache_manager.dart';
import '../../../../core/pdf/pdf_engine.dart';
import '../../../../core/theme/gov_theme.dart';

/// Render scale for thumbnails. PdfrxEngine clamps render scale to
/// 0.5..2.5, so 0.5 is the cheapest bitmap the engine will produce;
/// the strip displays it far smaller than native size.
const double pdfThumbnailScale = 0.5;

/// A lazy strip of page thumbnails, rendered through the existing
/// [PdfCacheManager]/engine path (no second rendering pipeline).
///
/// The strip should be given its OWN cache instance: thumbnail
/// renders would otherwise evict the full-size pages the reader is
/// looking at from the shared 10-entry cache.
class PageThumbnailStrip extends StatelessWidget {
  final PdfDocumentHandle doc;
  final PdfCacheManager cache;
  final int totalPages;
  final int currentPage;

  /// Real per-page sizes (PDF points) when known, for aspect-accurate
  /// frames; pages without a known size fall back to A4's ratio.
  final List<ui.Size> pageSizes;
  final Axis axis;
  final ValueChanged<int> onSelect;

  const PageThumbnailStrip({
    super.key,
    required this.doc,
    required this.cache,
    required this.totalPages,
    required this.currentPage,
    required this.onSelect,
    this.pageSizes = const [],
    this.axis = Axis.vertical,
  });

  double _aspectFor(int page) {
    if (page >= 1 && page <= pageSizes.length) {
      final s = pageSizes[page - 1];
      if (s.width > 0 && s.height > 0) return s.width / s.height;
    }
    return 595 / 842; // A4 portrait
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final vertical = axis == Axis.vertical;
    return Container(
      color: t.surface,
      child: ListView.builder(
        scrollDirection: axis,
        padding: const EdgeInsets.all(8),
        itemCount: totalPages,
        itemBuilder: (c, i) {
          final page = i + 1;
          final selected = page == currentPage;
          final thumb = AspectRatio(
            aspectRatio: _aspectFor(page),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: selected ? t.accent : t.border,
                  width: selected ? 2 : 1,
                ),
              ),
              child: _ThumbnailImage(cache: cache, doc: doc, page: page),
            ),
          );
          return Padding(
            padding: EdgeInsets.only(
              right: vertical ? 0 : 8,
              bottom: vertical ? 8 : 0,
            ),
            child: InkWell(
              onTap: () => onSelect(page),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: vertical ? 68 : null,
                    height: vertical ? null : 84,
                    child: thumb,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$page',
                    style: TextStyle(
                      color: selected ? t.accentDeep : t.ink3,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ThumbnailImage extends StatefulWidget {
  final PdfCacheManager cache;
  final PdfDocumentHandle doc;
  final int page;
  const _ThumbnailImage({required this.cache, required this.doc, required this.page});

  @override
  State<_ThumbnailImage> createState() => _ThumbnailImageState();
}

class _ThumbnailImageState extends State<_ThumbnailImage> {
  late Future<ui.Image> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.cache.getPage(widget.doc, widget.page, scale: pdfThumbnailScale);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ui.Image>(
      future: _future,
      builder: (c, snap) {
        if (snap.hasData) {
          return RawImage(image: snap.data, fit: BoxFit.contain);
        }
        if (snap.hasError) {
          return Icon(Icons.broken_image_outlined, size: 18, color: context.gov.ink3);
        }
        return Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: context.gov.ink3),
          ),
        );
      },
    );
  }
}
