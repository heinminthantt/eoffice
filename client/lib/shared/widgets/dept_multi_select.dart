import 'package:flutter/material.dart';
import '../../core/theme/gov_theme.dart';
import '../../l10n/app_localizations.dart';

/// Searchable multi-select for departments. Replaces chip walls that stop
/// working past a handful of items: one compact trigger row, full search +
/// checkboxes inside, selected count always visible.
///
/// [lockedBy] maps dept id → holder name for the assignment context (shows
/// a lock; the holder is named in the row so takeovers are no surprise).
class DeptMultiSelect extends StatelessWidget {
  final List<Map<String, dynamic>> depts;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final Map<String, String>? lockedBy;
  final String? title;
  const DeptMultiSelect({
    super.key,
    required this.depts,
    required this.selected,
    required this.onChanged,
    this.lockedBy,
    this.title,
  });

  String _summary(AppLocalizations l10n) {
    if (selected.isEmpty) return l10n.selectDepts;
    final names = [
      for (final d in depts)
        if (selected.contains(govMetaId(d)) && govMetaName(d).isNotEmpty) govMetaName(d),
    ];
    final shown = names.take(2).join(', ');
    final rest = names.length - names.take(2).length;
    final base = rest > 0 ? '$shown +$rest' : shown;
    return '${l10n.selectedN(selected.length)}${base.isEmpty ? '' : ' · $base'}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    return InkWell(
      onTap: () async {
        final result = await showDialog<Set<String>>(
          context: context,
          builder: (ctx) => Dialog(
            insetPadding: const EdgeInsets.all(20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480, maxHeight: 560),
              child: _DeptPickerSheet(
                title: title ?? l10n.selectDepts,
                depts: depts,
                initial: selected,
                lockedBy: lockedBy,
              ),
            ),
          ),
        );
        if (result != null) onChanged(result);
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(Icons.account_balance_outlined, size: 16, color: t.ink3),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _summary(l10n),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected.isEmpty ? FontWeight.w400 : FontWeight.w600,
                  color: selected.isEmpty ? t.ink3 : t.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.expand_more_rounded, color: t.ink3, size: 18),
          ],
        ),
      ),
    );
  }
}

class _DeptPickerSheet extends StatefulWidget {
  final String title;
  final List<Map<String, dynamic>> depts;
  final Set<String> initial;
  final Map<String, String>? lockedBy;
  const _DeptPickerSheet({
    required this.title,
    required this.depts,
    required this.initial,
    this.lockedBy,
  });

  @override
  State<_DeptPickerSheet> createState() => _DeptPickerSheetState();
}

class _DeptPickerSheetState extends State<_DeptPickerSheet> {
  late Set<String> _sel = Set.of(widget.initial);
  String _query = '';
  final _search = TextEditingController();

  // Filter result memoised per (query, depts identity): it used to be
  // recomputed from scratch on every build.
  String? _visQuery;
  List<Map<String, dynamic>>? _visDepts;
  List<Map<String, dynamic>> _visCache = [];

  List<Map<String, dynamic>> get _visible {
    if (_visQuery != _query || !identical(_visDepts, widget.depts)) {
      _visQuery = _query;
      _visDepts = widget.depts;
      final q = _query.trim().toLowerCase();
      _visCache = [
        for (final d in widget.depts)
          if (govMetaName(d).isNotEmpty &&
              (q.isEmpty ||
                  govMetaName(d).toLowerCase().contains(q) ||
                  govMetaId(d).toLowerCase().contains(q)))
            d,
      ];
    }
    return _visCache;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    final visible = _visible;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(widget.title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: t.ink)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(4)),
                child: Text(l10n.selectedN(_sel.length),
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: t.accentDeep)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: l10n.searchDepts,
              prefixIcon: const Icon(Icons.search_rounded),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: visible.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(l10n.noDeptsFound, style: TextStyle(color: t.ink3, fontSize: 13)),
                    ),
                  )
                : ListView.builder(
                    // No shrinkWrap: the Flexible parent already bounds the
                    // height, so the list scrolls itself and stays lazy.
                    itemCount: visible.length,
                    itemBuilder: (context, i) {
                      final d = visible[i];
                      final id = govMetaId(d);
                      final holder = widget.lockedBy?[id];
                      final locked = holder != null && holder.isNotEmpty;
                      final checked = _sel.contains(id);
                      return CheckboxListTile(
                        // Held by another admin: visible but untappable.
                        // Unassign it on the holder's card first — exclusivity
                        // is never overridden from here.
                        enabled: !locked,
                        value: checked,
                        onChanged: locked
                            ? null
                            : (_) => setState(() {
                                  if (!checked) {
                                    _sel.add(id);
                                  } else {
                                    _sel.remove(id);
                                  }
                                }),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(govMetaName(d),
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: t.ink)),
                        subtitle: holder != null && holder.isNotEmpty
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_outline_rounded, size: 12, color: t.warning),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(l10n.heldBy(holder),
                                        style: TextStyle(fontSize: 12, color: t.warning),
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                ],
                              )
                            : null,
                      );
                    },
                  ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton(
                onPressed: () => setState(() => _sel.clear()),
                child: Text(l10n.clearAllB),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.pop(context, _sel),
                child: Text(l10n.doneB),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
