import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';

class DepartmentsScreen extends ConsumerStatefulWidget {
  const DepartmentsScreen({super.key});

  @override
  ConsumerState<DepartmentsScreen> createState() => _DepartmentsScreenState();
}

class _DepartmentsScreenState extends ConsumerState<DepartmentsScreen> {
  List<Map<String, dynamic>> _depts = [];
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
      final r = await ref.read(adminRepoProvider).departments();
      if (!mounted) return;
      setState(() {
        _depts = r;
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
      await ref.read(adminRepoProvider).createDepartment({
        'name': _name.text.trim(),
        'code': _code.text.trim(),
        'sort_order': int.tryParse(_order.text) ?? 0,
      });
      _name.clear();
      _code.clear();
      _order.text = '0';
      setState(() {
        _flash = AppLocalizations.of(context)!.createdM;
        _error = null;
      });
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  void _startEdit(Map<String, dynamic> d) {
    setState(() {
      _editing = d;
      _eName.text = d['name'] ?? '';
      _eCode.text = d['code'] ?? '';
      _eOrder.text = (d['sort_order'] ?? 0).toString();
      _eActive = d['is_active'] ?? true;
    });
  }

  Future<void> _saveEdit() async {
    if (_editing == null) return;
    setState(() => _savingEdit = true);
    try {
      await ref.read(adminRepoProvider).updateDepartment(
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
        _flash = AppLocalizations.of(context)!.updatedM;
        _error = null;
      });
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _savingEdit = false);
    }
  }

  Future<void> _toggleActive(Map<String, dynamic> d) async {
    try {
      await ref.read(adminRepoProvider).updateDepartment(
        d['id'].toString(),
        {
          'name': d['name'],
          'code': d['code'],
          'sort_order': d['sort_order'],
          'is_active': !(d['is_active'] ?? true),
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
      await ref.read(adminRepoProvider).deleteDepartment(id);
      setState(() {
        _flash = AppLocalizations.of(context)!.deletedM;
        _error = null;
      });
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 40),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GovPageHeader(
          title: AppLocalizations.of(context)!.manageDeptsT,
          subtitle: AppLocalizations.of(context)!.manageDeptsSub,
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

        // Add Department Card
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
                AppLocalizations.of(context)!.addDeptH,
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

        // Departments Table / Card list mirroring Admin/Departments/Index.vue:32-81
        LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 720;

            if (_depts.isEmpty && !_loading) {
              return Center(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(AppLocalizations.of(context)!.noDeptsFound,
                          style: TextStyle(color: context.gov.ink2))));
            }

            if (!isDesktop) {
              // Mobile cards
              return Column(
                children: _depts.map((dept) {
                  final isActive = dept['is_active'] == true;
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
                            Text(dept['name'] ?? '',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: context.gov.ink)),
                            Text(
                              isActive
                                  ? AppLocalizations.of(context)!.activeT
                                  : AppLocalizations.of(context)!.inactiveT,
                              style: TextStyle(
                                color: isActive
                                    ? context.gov.positive
                                    : context.gov.ink2,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('${dept['code']} · order ${dept['sort_order']}',
                            style: govMonoStyle.copyWith(
                                fontSize: 11,
                                color: context.gov.ink2)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                                child: GovButton.secondary(
                                    onPressed: () => _startEdit(dept),
                                    child: Text(AppLocalizations.of(context)!.editB))),
                            const SizedBox(width: 8),
                            Expanded(
                                child: GovButton.secondary(
                                    onPressed: () => _toggleActive(dept),
                                    child: Text(
                                        isActive
                                            ? AppLocalizations.of(context)!.deactivateB
                                            : AppLocalizations.of(context)!.activateB))),
                            const SizedBox(width: 8),
                            GovButton.danger(
                                onPressed: () =>
                                    setState(() => _deleteTarget = dept),
                                child: Text(AppLocalizations.of(context)!.deleteB)),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            }

            // Desktop Gov Table
            return Container(
              decoration: BoxDecoration(
                color: context.gov.surface,
                border: Border.all(color: context.gov.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2.0),
                    1: FlexColumnWidth(1.2),
                    2: FlexColumnWidth(1.0),
                    3: FlexColumnWidth(1.2),
                    4: FlexColumnWidth(2.2),
                  },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: context.gov.muted,
                        border:
                            Border(bottom: BorderSide(color: context.gov.borderStrong)),
                      ),
                      children: [
                        _DeptTableHeader(AppLocalizations.of(context)!.nameL),
                        _DeptTableHeader(AppLocalizations.of(context)!.codeL),
                        _DeptTableHeader(AppLocalizations.of(context)!.orderL),
                        _DeptTableHeader(AppLocalizations.of(context)!.stateH),
                        _DeptTableHeader(AppLocalizations.of(context)!.actionH),
                      ],
                    ),
                    ..._depts.map((dept) {
                      final isActive = dept['is_active'] == true;
                      return TableRow(
                        decoration: BoxDecoration(
                          border: Border(
                              bottom: BorderSide(color: context.gov.border)),
                        ),
                        children: [
                          _DeptTableCell(Text(dept['name'] ?? '',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: context.gov.ink))),
                          _DeptTableCell(Text(dept['code'] ?? '',
                              style: govMonoStyle.copyWith(
                                  fontSize: 12,
                                  color: context.gov.ink2))),
                          _DeptTableCell(Text('${dept['sort_order'] ?? 0}',
                              style: TextStyle(
                                  fontSize: 13, color: context.gov.ink2))),
                          _DeptTableCell(
                            Text(
                              isActive
                                  ? AppLocalizations.of(context)!.activeT
                                  : AppLocalizations.of(context)!.inactiveT,
                              style: TextStyle(
                                color: isActive
                                    ? context.gov.positive
                                    : context.gov.ink2,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          _DeptTableCell(
                            // Compact actions: three full-size buttons never
                            // fit this column on tablets — Wrap lets them
                            // flow instead of overflowing the row.
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                GovTableAction(
                                  label: AppLocalizations.of(context)!.editB,
                                  onPressed: () => _startEdit(dept),
                                ),
                                GovTableAction(
                                  label: isActive
                                      ? AppLocalizations.of(context)!.deactivateB
                                      : AppLocalizations.of(context)!.activateB,
                                  onPressed: () => _toggleActive(dept),
                                ),
                                GovTableAction(
                                  label: AppLocalizations.of(context)!.deleteB,
                                  danger: true,
                                  onPressed: () => setState(() => _deleteTarget = dept),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            );
          },
        ),

        // Edit Modal Dialog mirroring Admin/Departments/Index.vue:84-115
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
                    Text(AppLocalizations.of(context)!.editDeptT,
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

        // Delete Confirm Modal mirroring Admin/Departments/Index.vue:117-126
        if (_deleteTarget != null)
          AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            title: Text(AppLocalizations.of(context)!.deleteDeptT,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: context.gov.ink)),
            content: Text(
                AppLocalizations.of(context)!.deleteDeptM((_deleteTarget!['name'] ?? '').toString()),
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
    );
  }
}

class _DeptTableHeader extends StatelessWidget {
  final String title;
  const _DeptTableHeader(this.title);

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

class _DeptTableCell extends StatelessWidget {
  final Widget child;
  const _DeptTableCell(this.child);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: child,
    );
  }
}

