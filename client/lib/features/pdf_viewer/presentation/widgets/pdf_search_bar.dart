import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/gov_theme.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../logic/pdf_search_controller.dart';

/// Floating search card for the viewer: query field, live match
/// count as results stream in, previous/next navigation and close.
///
/// Navigation callbacks hand the target match back to the screen,
/// which owns page jumping.
class PdfSearchBar extends StatefulWidget {
  final PdfSearchController controller;
  final ValueChanged<PdfSearchMatch> onNavigate;
  final VoidCallback onClose;

  const PdfSearchBar({
    super.key,
    required this.controller,
    required this.onNavigate,
    required this.onClose,
  });

  @override
  State<PdfSearchBar> createState() => _PdfSearchBarState();
}

class _PdfSearchBarState extends State<PdfSearchBar> {
  final TextEditingController _field = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      widget.controller.search(v);
    });
  }

  void _go(int delta) {
    final m = delta > 0 ? widget.controller.next() : widget.controller.previous();
    if (m != null) widget.onNavigate(m);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final c = widget.controller;
          final hasQuery = _field.text.trim().isNotEmpty || c.query.isNotEmpty;
          String status;
          if (!hasQuery) {
            status = '';
          } else if (c.matches.isNotEmpty) {
            status = l10n.searchCount((c.currentIndex ?? 0) + 1, c.matches.length);
          } else if (c.completed) {
            status = l10n.searchNoResults;
          } else {
            status = '';
          }
          return Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _field,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: _onChanged,
                  onSubmitted: (v) async {
                    _debounce?.cancel();
                    await c.search(v);
                    final first = c.current;
                    if (first != null) widget.onNavigate(first);
                  },
                  style: TextStyle(color: t.ink, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: l10n.searchHintPdf,
                    hintStyle: TextStyle(color: t.ink3, fontSize: 14),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  ),
                ),
              ),
              if (c.isSearching)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: t.accent),
                  ),
                ),
              if (status.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: t.ink2,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              IconButton(
                icon: Icon(Icons.keyboard_arrow_up_rounded, color: t.ink2, size: 22),
                tooltip: l10n.searchPrev,
                onPressed: c.matches.isEmpty ? null : () => _go(-1),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                icon: Icon(Icons.keyboard_arrow_down_rounded, color: t.ink2, size: 22),
                tooltip: l10n.searchNext,
                onPressed: c.matches.isEmpty ? null : () => _go(1),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, color: t.ink2, size: 20),
                tooltip: l10n.searchClose,
                onPressed: widget.onClose,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
              ),
            ],
          );
        },
      ),
    );
  }
}
