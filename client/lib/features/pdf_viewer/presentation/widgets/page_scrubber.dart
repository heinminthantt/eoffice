import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../../core/theme/gov_theme.dart';
import '../../../../../l10n/app_localizations.dart';

/// Slim page scrubber in the Xodo pattern: drag along the track and
/// a bubble with the target page's thumbnail + "Page X of N" follows
/// the thumb; releasing jumps. A plain tap jumps straight to the
/// tapped position. The hit area is a full 44 tall even though the
/// visible track is a 4 hairline.
class PageScrubber extends StatefulWidget {
  final int totalPages;
  final int currentPage;

  /// Loads a small preview image for a page (the screen passes its
  /// thumbnail cache). Null disables the bubble thumbnail; the page
  /// label still shows.
  final Future<ui.Image> Function(int page)? previewLoader;
  final ValueChanged<int> onJump;

  const PageScrubber({
    super.key,
    required this.totalPages,
    required this.currentPage,
    required this.onJump,
    this.previewLoader,
  });

  @override
  State<PageScrubber> createState() => _PageScrubberState();
}

class _PageScrubberState extends State<PageScrubber> {
  int? _dragPage;
  double _dragX = 0;
  Future<ui.Image>? _previewFuture;
  int _previewPage = 0;

  int _pageForX(double x, double width) {
    if (width <= 0 || widget.totalPages <= 1) return 1;
    final f = (x / width).clamp(0.0, 1.0).toDouble();
    return (f * (widget.totalPages - 1)).round() + 1;
  }

  void _updateDrag(double x, double width) {
    final page = _pageForX(x, width);
    setState(() {
      _dragPage = page;
      _dragX = x;
    });
    if (widget.previewLoader != null && page != _previewPage) {
      _previewPage = page;
      _previewFuture = widget.previewLoader!(page);
    }
  }

  void _endDrag() {
    final page = _dragPage;
    setState(() => _dragPage = null);
    if (page != null) widget.onJump(page);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final total = widget.totalPages < 1 ? 1 : widget.totalPages;
    final active = _dragPage ?? widget.currentPage;
    final fraction = total <= 1 ? 0.0 : (active - 1) / (total - 1);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final thumbX = fraction * width;
        return SizedBox(
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Track + thumb + gestures.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (d) => _updateDrag(d.localPosition.dx, width),
                  onHorizontalDragUpdate: (d) => _updateDrag(d.localPosition.dx, width),
                  onHorizontalDragEnd: (_) => _endDrag(),
                  onTapDown: (d) => _updateDrag(d.localPosition.dx, width),
                  onTapUp: (_) => _endDrag(),
                  child: Center(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: fraction.clamp(0.0, 1.0).toDouble(),
                          child: Container(
                            decoration: BoxDecoration(
                              color: t.accent,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: (thumbX - 9).clamp(0.0, (width - 18).clamp(0.0, double.infinity)).toDouble(),
                top: 13,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: t.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.surface, width: 2),
                  ),
                ),
              ),
              // Drag bubble: thumbnail + page label, following the thumb.
              if (_dragPage != null)
                Positioned(
                  left: (_dragX - 45).clamp(0.0, (width - 90).clamp(0.0, double.infinity)).toDouble(),
                  top: -118,
                  child: Container(
                    width: 90,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: t.border),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 76,
                          child: _previewFuture == null
                              ? Icon(Icons.description_outlined, color: t.ink3)
                              : FutureBuilder<ui.Image>(
                                  future: _previewFuture,
                                  builder: (c, snap) => snap.hasData
                                      ? RawImage(image: snap.data, fit: BoxFit.contain)
                                      : Icon(Icons.description_outlined, color: t.ink3),
                                ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppLocalizations.of(context)!.pageOfN(_dragPage!, total),
                          style: TextStyle(color: t.ink, fontSize: 10.5, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
