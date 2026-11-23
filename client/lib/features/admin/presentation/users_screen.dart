import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/dept_multi_select.dart';

/// Users & Access: create accounts, activate/deactivate, and assign
/// departments to admins. Replacing an admin's set instantly revokes
/// their access to removed departments (backend policy-scoped).
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _admins = [];
  List<Map<String, dynamic>> _depts = [];
  Timer? _searchDebounce;
  bool _loading = true;
  String? _flash, _error;
  final _search = TextEditingController();
  String _roleFilter = '';

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _role = 'uploader';
  String? _homeDeptId;
  final Set<String> _newAdminDepts = {};
  bool _saving = false;

  /// Checkbox drafts per admin id, seeded from current assignments.
  final Map<String, Set<String>> _drafts = {};
  String? _savingId;
  /// Focus one admin's card (null = show all). Survives reloads by id.
  String? _selectedAdminId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _search.dispose();
    super.dispose();
  }

  // Search used to reload from the network on every keystroke; debounce it
  // like the document list (350ms).
  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), _load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final props = await ref.read(adminRepoProvider).users(
            search: _search.text.trim().isEmpty ? null : _search.text.trim(),
            role: _roleFilter.isEmpty ? null : _roleFilter,
          );
      if (!mounted) return;
      // Raw list (not meta-shaped) — preserves role/department/assignments.
      final rawUsers = props['users'];
      final list = <Map<String, dynamic>>[];
      if (rawUsers is List) {
        for (final u in rawUsers) {
          if (u is Map) list.add(Map<String, dynamic>.from(u));
        }
      }
      final depts = govMetaList(props['departments']);
      _drafts.clear();
      for (final u in list) {
        if ((u['role'] ?? '') == 'admin') {
          final assigned = u['assigned_departments'];
          final ids = <String>{};
          if (assigned is List) {
            for (final d in assigned) {
              if (d is Map && d['id'] != null) ids.add(d['id'].toString());
            }
          }
          _drafts[u['id'].toString()] = ids;
        }
      }
      setState(() {
        _users = list;
        _admins = list.where((u) => (u['role'] ?? '') == 'admin').toList();
        _depts = depts;
        if (_homeDeptId == null && depts.isNotEmpty) {
          _homeDeptId = govMetaId(depts.first);
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty || _email.text.trim().isEmpty || _password.text.length < 8) {
      setState(() => _error = AppLocalizations.of(context)!.credsRequired);
      return;
    }
    if (_role == 'uploader' && _homeDeptId == null) {
      setState(() => _error = AppLocalizations.of(context)!.pickHome);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(adminRepoProvider).createUser({
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'password': _password.text,
        'role': _role,
        if (_role == 'uploader') 'department_id': int.parse(_homeDeptId!),
        // Assignments at creation (searchable picker below, no chip wall).
        if (_role == 'admin') 'department_ids': _newAdminDepts.map(int.parse).toList(),
      });
      _name.clear();
      _email.clear();
      _password.clear();
      _newAdminDepts.clear();
      if (!mounted) return;
      setState(() => _flash = AppLocalizations.of(context)!.createdOk);
      _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveAssignments(Map<String, dynamic> admin) async {
    final id = admin['id'].toString();
    setState(() => _savingId = id);
    try {
      final ids = (_drafts[id] ?? {}).map(int.parse).toList();
      await ref.read(adminRepoProvider).syncAssignments(id, ids);
      if (!mounted) return;
      setState(() => _flash = AppLocalizations.of(context)!.assignedOk((admin['name'] ?? '').toString()));
      _load();
    } catch (e) {
      // Locked rows are untappable, so a conflict here means the data
      // changed under us (another sysadmin moved it) — reload to show truth.
      if (mounted) {
        setState(() => _error = e.toString());
        _load();
      }
    } finally {
      if (mounted) setState(() => _savingId = null);
    }
  }

  Future<void> _editAccount(Map<String, dynamic> u) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => _EditAccountDialog(user: u, depts: _depts),
    );
    if (saved == true) _load();
  }

  Future<void> _vpnDialog(Map<String, dynamic> u) async {
    await showDialog(
      context: context,
      builder: (ctx) => _VpnDialog(user: u),
    );
    // Access may have changed inside the dialog — refresh so the
    // vpn_active state on the tiles tells the truth again.
    if (mounted) _load();
  }

  Future<void> _toggleActive(Map<String, dynamic> u) async {
    try {
      await ref.read(adminRepoProvider).toggleUserActive(u['id'].toString());
      if (!mounted) return;
      setState(() => _flash = (u['is_active'] == true) ? AppLocalizations.of(context)!.deactivatedM((u['name'] ?? '').toString()) : AppLocalizations.of(context)!.activatedM((u['name'] ?? '').toString()));
      _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  String _accessLabel(Map<String, dynamic> u) {
    if ((u['role'] ?? '') == 'admin') {
      final a = u['assigned_departments'];
      if (a is List && a.isNotEmpty) {
        return a.map((d) => (d is Map ? (d['code'] ?? d['name'] ?? '') : '').toString()).where((e) => e.isNotEmpty).join(', ');
      }
      return AppLocalizations.of(context)!.noDepts;
    }
    final d = u['department'];
    if (d is Map) return '${d['name'] ?? ''} (${d['code'] ?? ''})';
    return AppLocalizations.of(context)!.noDept;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final admins = _admins;
    final visibleAdmins = _selectedAdminId == null
        ? admins
        : admins.where((a) => a['id'].toString() == _selectedAdminId).toList();
    final showSkeleton = _loading && _users.isEmpty;
    return ColoredBox(
      color: context.gov.canvas,
      child: RefreshIndicator(
        color: context.gov.accent,
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GovPageHeader(
                    title: AppLocalizations.of(context)!.usersT,
                    subtitle: _users.isEmpty ? AppLocalizations.of(context)!.accountsSub : AppLocalizations.of(context)!.accountsN(_users.length),
                  ),
                  const SizedBox(height: 14),
                  if (_flash != null)
                    _Banner(text: _flash!, ok: true, onClose: () => setState(() => _flash = null)),
                  if (_error != null)
                    _Banner(text: _error!, ok: false, onClose: () => setState(() => _error = null)),
                  if (showSkeleton) const GovListSkeleton(rows: 4),
                ],
              ),
            ),
            if (!showSkeleton) ...[
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CreateCard(
                    name: _name,
                    email: _email,
                    password: _password,
                    role: _role,
                    homeDeptId: _homeDeptId,
                    depts: _depts,
                    newAdminDepts: _newAdminDepts,
                    saving: _saving,
                    onRole: (v) => setState(() => _role = v),
                    onHomeDept: (v) => setState(() => _homeDeptId = v),
                    onAdminDepts: (v) => setState(() {
                      _newAdminDepts
                        ..clear()
                        ..addAll(v);
                    }),
                    onCreate: _create,
                  ),
                  const SizedBox(height: 20),
                  GovSectionLabel(AppLocalizations.of(context)!.assignT),
                  const SizedBox(height: 6),
                  Text(
                    AppLocalizations.of(context)!.assignSub,
                    style: TextStyle(fontSize: 13, color: context.gov.ink2),
                  ),
                  const SizedBox(height: 10),
                  // Pick one admin to manage, or leave on all.
                  DropdownButtonFormField<String?>(
                    value: _selectedAdminId,
                    decoration: InputDecoration(hintText: l10n.manageWho),
                    items: [
                      DropdownMenuItem(value: null, child: Text(l10n.allAdmins)),
                      ...admins.map((a) => DropdownMenuItem(
                            value: a['id'].toString(),
                            child: Text('${a['name'] ?? ''} (${(a['email'] ?? '').toString()})',
                                overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (v) => setState(() => _selectedAdminId = v),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            if (admins.isEmpty)
              SliverToBoxAdapter(
                child: Text(AppLocalizations.of(context)!.noAdmins,
                    style: TextStyle(fontSize: 13, color: context.gov.ink2)),
              )
            else
              // Lazy: assignment cards build only when scrolled into view
              // (previously every card was built in one eager Column).
              SliverList.builder(
                itemCount: visibleAdmins.length,
                itemBuilder: (context, i) {
                  final a = visibleAdmins[i];
                  return _AssignmentCard(
                    admin: a,
                    depts: _depts,
                    draft: _drafts[a['id'].toString()] ?? {},
                    saving: _savingId == a['id'].toString(),
                    holderOf: (deptId) {
                      for (final d in _depts) {
                        if (govMetaId(d) != deptId) continue;
                        final h = d['holder'];
                        if (h is Map && h['admin_id'].toString() != a['id'].toString()) {
                          return (h['admin_name'] ?? '').toString();
                        }
                      }
                      return null;
                    },
                    onToggle: (id) => setState(() {
                      final s = _drafts.putIfAbsent(a['id'].toString(), () => <String>{});
                      if (!s.remove(id)) s.add(id);
                    }),
                    onSave: () => _saveAssignments(a),
                  );
                },
              ),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  GovSectionLabel(AppLocalizations.of(context)!.allAccs),
                  const SizedBox(height: 10),
                  GovSearchField(
                    hint: 'Search name / email / phone',
                    controller: _search,
                    onChanged: _onSearchChanged,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _roleFilter.isEmpty ? null : _roleFilter,
                    decoration: const InputDecoration(hintText: 'All roles'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All roles')),
                      DropdownMenuItem(value: 'uploader', child: Text('Uploaders')),
                      DropdownMenuItem(value: 'admin', child: Text('Admins')),
                      DropdownMenuItem(value: 'system_admin', child: Text('System admins')),
                    ],
                    onChanged: (v) {
                      _roleFilter = v ?? '';
                      _load();
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            // Lazy user tiles, same reasoning as the assignment cards.
            SliverList.builder(
              itemCount: _users.length,
              itemBuilder: (context, i) {
                final u = _users[i];
                return _UserTile(
                  user: u,
                  access: _accessLabel(u),
                  onToggle: () => _toggleActive(u),
                  onEdit: () => _editAccount(u),
                  onVpn: () => _vpnDialog(u),
                );
              },
            ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String text;
  final bool ok;
  final VoidCallback onClose;
  const _Banner({required this.text, required this.ok, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ok ? context.gov.positiveSoft : context.gov.dangerSoft,
        border: Border.all(color: ok ? context.gov.positiveLine : context.gov.dangerLine),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: context.gov.ink))),
          IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: onClose, visualDensity: VisualDensity.compact),
        ],
      ),
    );
  }
}

class _CreateCard extends StatelessWidget {
  final TextEditingController name, email, password;
  final String role;
  final String? homeDeptId;
  final List<Map<String, dynamic>> depts;
  final Set<String> newAdminDepts;
  final bool saving;
  final ValueChanged<String> onRole, onHomeDept;
  final ValueChanged<Set<String>> onAdminDepts;
  final VoidCallback onCreate;
  const _CreateCard({
    required this.name,
    required this.email,
    required this.password,
    required this.role,
    required this.homeDeptId,
    required this.depts,
    required this.newAdminDepts,
    required this.saving,
    required this.onRole,
    required this.onHomeDept,
    required this.onAdminDepts,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    return GovCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppLocalizations.of(context)!.createAcc, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.gov.ink)),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.fullName)),
          const SizedBox(height: 10),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.emailL)),
          const SizedBox(height: 10),
          TextField(controller: password, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.tempPw)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: role,
            decoration: const InputDecoration(),
            items: [
              DropdownMenuItem(value: 'uploader', child: Text(AppLocalizations.of(context)!.roleUp)),
              DropdownMenuItem(value: 'admin', child: Text(AppLocalizations.of(context)!.roleAdmin)),
              DropdownMenuItem(value: 'system_admin', child: Text(AppLocalizations.of(context)!.roleSystem)),
            ],
            onChanged: (v) => v != null ? onRole(v) : null,
          ),
          const SizedBox(height: 10),
          // Uploaders pick a home department. Admins assign theirs here at
          // creation (searchable — no 50-chip wall) or per admin below.
          if (role == 'uploader')
            DropdownButtonFormField<String>(
              key: ValueKey('home:$homeDeptId:${depts.length}'),
              initialValue: homeDeptId,
              decoration: InputDecoration(hintText: AppLocalizations.of(context)!.homeDept),
              items: depts.map((d) => DropdownMenuItem(value: govMetaId(d), child: Text(govMetaName(d)))).toList(),
              onChanged: (v) => v != null ? onHomeDept(v) : null,
            )
          else if (role == 'admin')
            DeptMultiSelect(
              depts: depts,
              selected: newAdminDepts,
              lockedBy: {
                for (final d in depts)
                  if (d['holder'] is Map) govMetaId(d): ((d['holder'] as Map)['admin_name'] ?? '').toString(),
              },
              onChanged: onAdminDepts,
              title: AppLocalizations.of(context)!.managesDepts,
            ),
          if (role == 'uploader' || role == 'admin') const SizedBox(height: 14),
          GovButton.primary(onPressed: saving ? null : onCreate, isLoading: saving, child: Text(AppLocalizations.of(context)!.createAcc)),
        ],
      ),
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  final Map<String, dynamic> admin;
  final List<Map<String, dynamic>> depts;
  final Set<String> draft;
  final bool saving;
  final ValueChanged<String> onToggle;
  final VoidCallback onSave;
  final String? Function(String deptId) holderOf;
  const _AssignmentCard({
    required this.admin,
    required this.depts,
    required this.draft,
    required this.saving,
    required this.onToggle,
    required this.onSave,
    required this.holderOf,
  });

  /// Locked map for the picker: dept id → holder name (other admins only).
  Map<String, String> _lockedBy() {
    final out = <String, String>{};
    for (final d in depts) {
      final id = govMetaId(d);
      if (govMetaName(d).isEmpty) continue;
      final holder = holderOf(id) ?? '';
      if (holder.isNotEmpty) out[id] = holder;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.gov.surface,
        border: Border.all(color: context.gov.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${admin['name'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w700, color: context.gov.ink)),
                    Text('${admin['email'] ?? ''}', style: govMonoStyle.copyWith(fontSize: 11, color: context.gov.ink3)),
                  ],
                ),
              ),
              FilledButton.tonal(
                onPressed: saving ? null : onSave,
                style: FilledButton.styleFrom(minimumSize: const Size(48, 40)),
                child: Text(saving ? AppLocalizations.of(context)!.savingB : AppLocalizations.of(context)!.saveB),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DeptMultiSelect(
            depts: depts,
            selected: draft,
            lockedBy: _lockedBy(),
            title: AppLocalizations.of(context)!.managesDepts,
            onChanged: (next) {
              // Sync the draft set in place so Save diffs correctly.
              for (final id in List.of(draft)) {
                if (!next.contains(id)) onToggle(id);
              }
              for (final id in next) {
                if (!draft.contains(id)) onToggle(id);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final Map<String, dynamic> user;
  final String access;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onVpn;
  const _UserTile({required this.user, required this.access, required this.onToggle, required this.onEdit, required this.onVpn});

  @override
  Widget build(BuildContext context) {
    final active = user['is_active'] == true;
    return Opacity(
      opacity: active ? 1 : 0.6,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.gov.surface,
          border: Border.all(color: context.gov.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: (user['role'] == 'admin') ? context.gov.accent : context.gov.accentSoft,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                (user['role'] == 'admin') ? Icons.admin_panel_settings_outlined : Icons.person_outline_rounded,
                color: (user['role'] == 'admin') ? context.gov.onAccent : context.gov.accentDeep,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${user['name'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w700, color: context.gov.ink)),
                  Text(access, style: TextStyle(fontSize: 12, color: context.gov.ink2), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text((user['role'] ?? '').toString().toUpperCase(),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: context.gov.ink3)),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      // Green key = this person can connect (server-provided
                      // vpn_active); grey = no VPN access.
                      icon: Icon(Icons.key_outlined, size: 19, color: user['vpn_active'] == true ? context.gov.positiveDeep : context.gov.ink2),
                      tooltip: 'VPN',
                      onPressed: onVpn,
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      icon: Icon(Icons.edit_outlined, size: 19, color: context.gov.ink2),
                      tooltip: AppLocalizations.of(context)!.editB,
                      onPressed: onEdit,
                      visualDensity: VisualDensity.compact,
                    ),
                    OutlinedButton(
                      onPressed: onToggle,
                      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 36), padding: const EdgeInsets.symmetric(horizontal: 10)),
                      child: Text(active ? AppLocalizations.of(context)!.deactivateB : AppLocalizations.of(context)!.activateB,
                          style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Edit one account: name, email, phone, password reset, and for uploaders
/// the home department. Returns true when something was saved.
class _EditAccountDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> user;
  final List<Map<String, dynamic>> depts;
  const _EditAccountDialog({required this.user, required this.depts});

  @override
  ConsumerState<_EditAccountDialog> createState() => _EditAccountDialogState();
}

class _EditAccountDialogState extends ConsumerState<_EditAccountDialog> {
  late final TextEditingController _name, _email, _phone, _password;
  String? _homeDeptId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: (widget.user['name'] ?? '').toString());
    _email = TextEditingController(text: (widget.user['email'] ?? '').toString());
    _phone = TextEditingController(text: (widget.user['phone'] ?? '').toString());
    _password = TextEditingController();
    final d = widget.user['department'];
    if (d is Map && d['id'] != null) _homeDeptId = d['id'].toString();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_name.text.trim().isEmpty || _email.text.trim().isEmpty) {
      setState(() => _error = l10n.credsRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final payload = <String, dynamic>{
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
        if (_password.text.isNotEmpty) 'password': _password.text,
        if ((widget.user['role'] ?? '') == 'uploader' && _homeDeptId != null)
          'department_id': int.parse(_homeDeptId!),
      };
      await ref.read(adminRepoProvider).updateUser(widget.user['id'].toString(), payload);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isUploader = (widget.user['role'] ?? '') == 'uploader';
    return AlertDialog(
      title: Text(l10n.editAccT),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _name, decoration: InputDecoration(hintText: l10n.fullName)),
            const SizedBox(height: 10),
            TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(hintText: l10n.emailL)),
            const SizedBox(height: 10),
            TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(hintText: l10n.phoneOpt)),
            const SizedBox(height: 10),
            TextField(controller: _password, obscureText: true, decoration: InputDecoration(hintText: l10n.newPwOpt)),
            if (isUploader) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _homeDeptId,
                decoration: InputDecoration(hintText: l10n.homeDept),
                items: widget.depts
                    .map((d) => DropdownMenuItem(value: govMetaId(d), child: Text(govMetaName(d))))
                    .toList(),
                onChanged: (v) => setState(() => _homeDeptId = v),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: context.gov.danger, fontSize: 13)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancelB)),
        FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.saveB)),
      ],
    );
  }
}

/// One-click VPN access for one person — the whole UI is a switch:
///
/// * On  → a device is issued with an automatic label. No typing, no
///   keys or IPs shown; the person's own app picks the config up via
///   the self-service flow, or the setup code below is used once.
/// * Off → asks first (this used to revoke instantly with no
///   confirmation), then revokes all their active devices.
/// * Reset access → issue a fresh device, then revoke the old ones.
///   Issue-first is deliberate: while ip_address is unique across
///   revoked rows (WG-1), revoking first can make the re-issue fail
///   on the freed IP. Batch 1's migration removes that constraint.
///
/// The setup code (QR + config text) exists only in memory, only right
/// after an issue/reset — the server shows it exactly once and it is
/// never persisted. It sits in a collapsed section because the normal
/// path (the person's own app) never needs it.
class _VpnDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> user;
  const _VpnDialog({required this.user});

  @override
  ConsumerState<_VpnDialog> createState() => _VpnDialogState();
}

class _VpnDialogState extends ConsumerState<_VpnDialog> {
  List<Map<String, dynamic>> _devices = [];
  bool _loading = true, _busy = false;
  String? _error, _onceConfig;

  List<Map<String, dynamic>> get _active => _devices
      .where((d) => (d['revoked_at'] ?? '').toString().isEmpty)
      .toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _devices = await ref
          .read(adminRepoProvider)
          .vpnDevices(widget.user['id'].toString());
    } catch (e) {
      _error = e.toString().replaceAll('Exception:', '').trim();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _turnOn() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(adminRepoProvider)
          .issueVpnDevice(widget.user['id'].toString(), 'phone');
      final cfg = (r['client_config'] ?? '').toString();
      if (cfg.isEmpty) throw Exception(l10n.vpnActionFailed);
      _onceConfig = cfg;
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String message, String action) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vpnTitle),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelB)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _turnOff() async {
    final l10n = AppLocalizations.of(context)!;
    final name = (widget.user['name'] ?? '').toString();
    if (!await _confirm(l10n.vpnTurnOffConfirm(name), l10n.vpnTurnOff)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      for (final d in _active) {
        await ref.read(adminRepoProvider).revokeVpnDevice(d['id'].toString());
      }
      _onceConfig = null;
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final l10n = AppLocalizations.of(context)!;
    final name = (widget.user['name'] ?? '').toString();
    if (!await _confirm(l10n.vpnResetConfirm(name), l10n.vpnResetAccess)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final previous = _active;
      final r = await ref
          .read(adminRepoProvider)
          .issueVpnDevice(widget.user['id'].toString(), 'phone');
      final cfg = (r['client_config'] ?? '').toString();
      if (cfg.isEmpty) throw Exception(l10n.vpnActionFailed);
      _onceConfig = cfg;
      for (final d in previous) {
        await ref.read(adminRepoProvider).revokeVpnDevice(d['id'].toString());
      }
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    final canConnect = _active.isNotEmpty;
    return AlertDialog(
      title: Text('${l10n.vpnTitle} — ${widget.user['name'] ?? ''}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_loading)
                const LinearProgressIndicator()
              else ...[
                Row(
                  children: [
                    Icon(Icons.circle, size: 11, color: canConnect ? t.positive : t.ink3),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        canConnect ? l10n.vpnCanConnect : l10n.vpnCannotConnect,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: t.ink),
                      ),
                    ),
                    if (_busy)
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    else
                      Switch(
                        value: canConnect,
                        onChanged: (v) => v ? _turnOn() : _turnOff(),
                      ),
                  ],
                ),
                if (canConnect)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _busy ? null : _reset,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: Text(l10n.vpnResetAccess),
                    ),
                  ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  title: Text(l10n.vpnSetupCode, style: TextStyle(fontSize: 13, color: t.ink)),
                  children: [
                    if (_onceConfig != null) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(l10n.vpnSetupCodeHelp, style: TextStyle(fontSize: 12, color: t.ink2)),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: QrImageView(
                          data: _onceConfig!,
                          size: 200,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(_onceConfig!, style: govMonoStyle.copyWith(fontSize: 11)),
                    ] else
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(l10n.vpnSetupCodeEmpty, style: TextStyle(fontSize: 12, color: t.ink2)),
                      ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: t.danger, fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.vpnCloseB)),
      ],
    );
  }
}
