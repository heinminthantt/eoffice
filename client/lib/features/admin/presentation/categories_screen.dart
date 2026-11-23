import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  List<Map<String, dynamic>> _cats = [];
  bool _loading = true;
  String? _flash, _error;
  final _name = TextEditingController(),
      _code = TextEditingController(),
      _order = TextEditingController(text: '0');

  Map<String, dynamic>? _editing;
  final _eName = TextEditingController(),
      _eCode = TextEditingController(),
      _eOrder = TextEditingController();
  bool _eActive = true;
  bool _savingEdit = false;
  Map<String, dynamic>? _deleteTarget;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _order.dispose();
    _eName.dispose();
    _eCode.dispose();
    _eOrder.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await ref.read(adminRepoProvider).categories();
      if (!mounted) return;
      setState(() {
        _cats = r;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    if (_name.text.trim().isEmpty || _code.text.trim().isEmpty) return;
    try {
      await ref.read(adminRepoProvider).createCategory({
        'name': _name.text.trim(),
        'code': _code.text.trim(),
        'sort_order': int.tryParse(_order.text) ?? 0,
      });
      _name.clear();
      _code.clear();
      _order.text = '0';
      setState(() {
        _flash = AppLocalizations.of(context)!.catCreatedM;
        _error = null;
      });
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  void _startEdit(Map<String, dynamic> c) {
    setState(() {
      _editing = c;
      _eName.text = c['name'] ?? '';
      _eCode.text = c['code'] ?? '';
      _eOrder.text = (c['sort_order'] ?? 0).toString();
      _eActive = c['is_active'] ?? true;
    });
  }

  Future<void> _saveEdit() async {
    if (_editing == null) return;
    setState(() => _savingEdit = true);
    try {
      await ref.read(adminRepoProvider).updateCategory(
        _editing!['id'].toString(),
        {
          'name': _eName.text.trim(),
          'code': _eCode.text.trim(),
          'sort_order': int.tryParse(_eOrder.text) ?? 0,
          'is_active': _eActive,
        },
      );
      setState(() {
        _editing = null;
        _flash = AppLocalizations.of(context)!.catUpdatedM;
        _error = null;
      });
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _savingEdit = false);
    }
  }

  Future<void> _toggleActive(Map<String, dynamic> c) async {
    try {
      await ref.read(adminRepoProvider).updateCategory(
        c['id'].toString(),
        {
          'name': c['name'],
          'code': c['code'],
          'sort_order': c['sort_order'],
          'is_active': !(c['is_active'] ?? true),
        },
      );
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _confirmDelete() async {
    if (_deleteTarget == null) return;
    final id = _deleteTarget!['id'].toString();
    setState(() => _deleteTarget = null);
    try {
      await ref.read(adminRepoProvider).deleteCategory(id);
      setState(() {
        _flash = AppLocalizations.of(context)!.catDeletedM;
        _error = null;
      });
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.gov.canvas,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
        GovPageHeader(
          title: AppLocalizations.of(context)!.manageCatsT,
          subtitle: AppLocalizations.of(context)!.manageCatsSub,
        ),
        const SizedBox(height: 16),

        // Flash message
        if (_flash != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.gov.positiveSoft,
              border: Border.all(color: context.gov.positiveLine),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(_flash!,
                style:
                    TextStyle(color: context.gov.positiveDeep, fontSize: 13)),
          ),
          const SizedBox(height: 12),
        ],

        // Error message
        if (_error != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.gov.dangerSoft,
              border: Border.all(color: context.gov.dangerLine),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(_error!,
                style: TextStyle(color: context.gov.dangerDeep, fontSize: 13)),
          ),
          const SizedBox(height: 12),
        ],

        // Add Category Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.gov.surface,
            border: Border.all(color: context.gov.border),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context)!.addCatH,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: context.gov.ink2,
                    letterSpacing: 0.8),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  SizedBox(
                    width: 180,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppLocalizations.of(context)!.nameL,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: context.gov.ink2)),
                        const SizedBox(height: 4),
                        TextField(
                            controller: _name,
                            decoration: const InputDecoration()),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppLocalizations.of(context)!.codeL,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: context.gov.ink2)),
                        const SizedBox(height: 4),
                        TextField(
                            controller: _code,
                            decoration: const InputDecoration()),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 80,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppLocalizations.of(context)!.orderL,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: context.gov.ink2)),
                        const SizedBox(height: 4),
                        TextField(
                            controller: _order,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration()),
                      ],
                    ),
                  ),
                  GovButton.primary(onPressed: _add, child: Text(AppLocalizations.of(context)!.addB)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        if (_loading)
          LinearProgressIndicator(color: context.gov.accent),

              ],
            ),
          ),

        // Categories Table / Card list mirroring Admin/Categories/Index.vue:32-81
        // SliverLayoutBuilder is the sliver twin of the old LayoutBuilder:
        // mobile cards and desktop table rows are now lazy SliverLists
        // instead of one eager Column/Table built in full.
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.crossAxisExtent >= 720;

            if (_cats.isEmpty && !_loading) {
              return SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(AppLocalizations.of(context)!.noCatsFound,
                        style: TextStyle(color: context.gov.ink2)),
                  ),
                ),
              );
            }

            if (!isDesktop) {
              return SliverList.builder(
                itemCount: _cats.length,
                itemBuilder: (context, i) => _catCard(_cats[i]),
              );
            }

            return SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(child: _catTableHeaderBox()),
                SliverList.builder(
                  itemCount: _cats.length,
                  itemBuilder: (context, i) =>
                      _catTableRowBox(_cats[i], i == _cats.length - 1),
                ),
              ],
            );
          },
        ),

        // Edit + delete modals (in-flow widgets, as before).
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
        // Edit Modal Dialog mirroring Admin/Categories/Index.vue:84-115
        if (_editing != null)
          Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: context.gov.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppLocalizations.of(context)!.editCatT,
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.gov.ink)),
                    const SizedBox(height: 16),
                    Text(AppLocalizations.of(context)!.nameL,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: context.gov.ink2)),
                    const SizedBox(height: 4),
                    TextField(
                        controller: _eName,
                        decoration: const InputDecoration()),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(AppLocalizations.of(context)!.codeL,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: context.gov.ink2)),
                              const SizedBox(height: 4),
                              TextField(
                                  controller: _eCode,
                                  decoration: const InputDecoration()),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(AppLocalizations.of(context)!.orderL,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: context.gov.ink2)),
                              const SizedBox(height: 4),
                              TextField(
                                  controller: _eOrder,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration()),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _eActive,
                      title: Text(AppLocalizations.of(context)!.activeT,
                          style:
                              TextStyle(fontSize: 14, color: context.gov.ink2)),
                      onChanged: (v) => setState(() => _eActive = v ?? true),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        GovButton.secondary(
                            onPressed: () => setState(() => _editing = null),
                            child: Text(AppLocalizations.of(context)!.cancelB)),
                        const SizedBox(width: 8),
                        GovButton.primary(
                            onPressed: _savingEdit ? null : _saveEdit,
                            isLoading: _savingEdit,
                            child: Text(AppLocalizations.of(context)!.saveB)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Delete Confirm Modal mirroring Admin/Categories/Index.vue:117-126
        if (_deleteTarget != null)
          AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            title: Text(AppLocalizations.of(context)!.deleteCatT,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: context.gov.ink)),
            content: Text(
                AppLocalizations.of(context)!.deleteCatM((_deleteTarget!['name'] ?? '').toString()),
                style: TextStyle(fontSize: 14, color: context.gov.ink2)),
            actions: [
              GovButton.secondary(
                  onPressed: () => setState(() => _deleteTarget = null),
                  child: Text(AppLocalizations.of(context)!.cancelB)),
              GovButton.danger(
                  onPressed: _confirmDelete, child: Text(AppLocalizations.of(context)!.deleteB)),
            ],
          ),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  static const Map<int, TableColumnWidth> _catColumnWidths = {
    0: FlexColumnWidth(2.0),
    1: FlexColumnWidth(1.2),
    2: FlexColumnWidth(1.0),
    3: FlexColumnWidth(1.2),
    4: FlexColumnWidth(2.2),
  };

  Widget _catCard(Map<String, dynamic> cat) {
    final isActive = cat['is_active'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.gov.surface,
        border: Border.all(color: context.gov.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(cat['name'] ?? '',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: context.gov.ink)),
              Text(
                isActive ? AppLocalizations.of(context)!.activeT : AppLocalizations.of(context)!.inactiveT,
                style: TextStyle(
                  color: isActive ? context.gov.positive : context.gov.ink2,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('${cat['code']} · order ${cat['sort_order']}',
              style: govMonoStyle.copyWith(fontSize: 11, color: context.gov.ink2)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: GovButton.secondary(
                      onPressed: () => _startEdit(cat),
                      child: Text(AppLocalizations.of(context)!.editB))),
              const SizedBox(width: 8),
              Expanded(
                  child: GovButton.secondary(
                      onPressed: () => _toggleActive(cat),
                      child: Text(isActive
                          ? AppLocalizations.of(context)!.deactivateB
                          : AppLocalizations.of(context)!.activateB))),
              const SizedBox(width: 8),
              GovButton.danger(
                  onPressed: () => setState(() => _deleteTarget = cat),
                  child: Text(AppLocalizations.of(context)!.deleteB)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _catTableHeaderBox() {
    return Container(
      decoration: BoxDecoration(
        color: context.gov.surface,
        border: Border(
          top: BorderSide(color: context.gov.border),
          left: BorderSide(color: context.gov.border),
          right: BorderSide(color: context.gov.border),
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
        child: Table(
          columnWidths: _catColumnWidths,
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: context.gov.muted,
                border: Border(bottom: BorderSide(color: context.gov.borderStrong)),
              ),
              children: [
                _CatTableHeader(AppLocalizations.of(context)!.nameL),
                _CatTableHeader(AppLocalizations.of(context)!.codeL),
                _CatTableHeader(AppLocalizations.of(context)!.orderL),
                _CatTableHeader(AppLocalizations.of(context)!.stateH),
                _CatTableHeader(AppLocalizations.of(context)!.actionH),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _catTableRowBox(Map<String, dynamic> cat, bool last) {
    final isActive = cat['is_active'] == true;
    return Container(
      decoration: BoxDecoration(
        color: context.gov.surface,
        border: Border(
          left: BorderSide(color: context.gov.border),
          right: BorderSide(color: context.gov.border),
          bottom: last ? BorderSide(color: context.gov.border) : BorderSide.none,
        ),
      ),
      child: ClipRRect(
        borderRadius:
            last ? const BorderRadius.vertical(bottom: Radius.circular(8)) : BorderRadius.zero,
        child: Table(
          columnWidths: _catColumnWidths,
          children: [
            TableRow(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.gov.border)),
              ),
              children: [
                _CatTableCell(Text(cat['name'] ?? '',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: context.gov.ink))),
                _CatTableCell(Text(cat['code'] ?? '',
                    style: govMonoStyle.copyWith(fontSize: 12, color: context.gov.ink2))),
                _CatTableCell(Text('${cat['sort_order'] ?? 0}',
                    style: TextStyle(fontSize: 13, color: context.gov.ink2))),
                _CatTableCell(
                  Text(
                    isActive ? AppLocalizations.of(context)!.activeT : AppLocalizations.of(context)!.inactiveT,
                    style: TextStyle(
                      color: isActive ? context.gov.positive : context.gov.ink2,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                _CatTableCell(
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      GovTableAction(
                        label: AppLocalizations.of(context)!.editB,
                        onPressed: () => _startEdit(cat),
                      ),
                      GovTableAction(
                        label: isActive
                            ? AppLocalizations.of(context)!.deactivateB
                            : AppLocalizations.of(context)!.activateB,
                        onPressed: () => _toggleActive(cat),
                      ),
                      GovTableAction(
                        label: AppLocalizations.of(context)!.deleteB,
                        danger: true,
                        onPressed: () => setState(() => _deleteTarget = cat),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CatTableHeader extends StatelessWidget {
  final String title;
  const _CatTableHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Text(
        title,
        style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w600, color: context.gov.ink2),
      ),
    );
  }
}

class _CatTableCell extends StatelessWidget {
  final Widget child;
  const _CatTableCell(this.child);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: child,
    );
  }
}
