import 'package:flutter/material.dart';
import '../../../../core/pdf/pdf_engine.dart';
import '../../../../core/theme/gov_theme.dart';
import '../../../../../l10n/app_localizations.dart';

/// The PDF's own outline (bookmark) tree, flattened with indentation.
///
/// [outline] is null while the outline is still loading and an empty
/// list when the document has none — scanned PDFs usually have no
/// outline, and the panel says so plainly instead of inventing one.
class OutlinePanel extends StatelessWidget {
  final List<PdfOutlineItem>? outline;
  final int currentPage;
  final ValueChanged<int> onSelectPage;

  const OutlinePanel({
    super.key,
    required this.outline,
    required this.currentPage,
    required this.onSelectPage,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      color: t.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Text(
              l10n.outlineTitle,
              style: TextStyle(color: t.ink, fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ),
          Divider(height: 1, color: t.border),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final t = context.gov;
    final l10n = AppLocalizations.of(context)!;
    if (outline == null) {
      return Center(child: CircularProgressIndicator(color: t.accent));
    }
    if (outline!.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bookmark_border_rounded, size: 32, color: t.ink3),
            const SizedBox(height: 10),
            Text(
              l10n.outlineEmpty,
              style: TextStyle(color: t.ink2, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    final rows = <(PdfOutlineItem, int)>[];
    void walk(List<PdfOutlineItem> items, int depth) {
      for (final item in items) {
        rows.add((item, depth));
        walk(item.children, depth + 1);
      }
    }

    walk(outline!, 0);
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (c, i) {
        final (item, depth) = rows[i];
        final page = item.pageNumber;
        final isCurrent = page != null && page == currentPage;
        return InkWell(
          onTap: page == null ? null : () => onSelectPage(page),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: EdgeInsets.only(
              left: 16.0 + depth * 18.0,
              right: 16,
              top: 8,
              bottom: 8,
            ),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.title,
                    style: TextStyle(
                      color: page == null ? t.ink3 : (isCurrent ? t.accentDeep : t.ink),
                      fontSize: 13,
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (page != null)
                  Text(
                    '$page',
                    style: TextStyle(
                      color: t.ink3,
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
