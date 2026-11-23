import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/providers.dart';
import '../../../core/files/file_pick_service.dart';
import '../../../core/security/encryption_service.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../shared/widgets/dept_multi_select.dart';
import '../../../l10n/app_localizations.dart';

/// Share with departments: admin sends an FYI document to one, several,
/// or all of THEIR departments. Copies land read-only — never the inbox.
class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({super.key});

  @override
  ConsumerState<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen> {
  final _title = TextEditingController();
  String? _categoryId;
  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _depts = [];
  final Set<String> _targets = {};
  String? _pickedName;
  Uint8List? _pickedBytes;
  String? _pickedPath;
  bool _loading = true, _sending = false;
  String? _error, _done;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Inbox props carry MY departments (scoped) + categories.
      final props = await ref.read(adminRepoProvider).inbox(view: 'action');
      if (!mounted) return;
      final cats = govMetaList(props['categories']);
      final depts = govMetaList(props['departments']);
      setState(() {
        _cats = cats;
        _depts = depts;
        _categoryId = cats.isNotEmpty ? govMetaId(cats.first) : null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggleAll() {
    setState(() {
      if (_targets.length == _depts.length) {
        _targets.clear();
      } else {
        _targets
          ..clear()
          ..addAll(_depts.map(govMetaId));
      }
    });
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePickService.pickPdf();
      if (picked == null) return; // user cancelled
      if (!EncryptionService.isValidPdfHeader(picked.bytes)) {
        setState(() => _error = AppLocalizations.of(context)!.errHeader);
        return;
      }
      setState(() {
        _pickedName = picked.name;
        _pickedBytes = picked.bytes;
        _pickedPath = picked.path;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
      }
    }
  }

  Future<void> _send() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = AppLocalizations.of(context)!.errTitle);
      return;
    }
    if (_categoryId == null) {
      setState(() => _error = AppLocalizations.of(context)!.errCat);
      return;
    }
    if (_targets.isEmpty) {
      setState(() => _error = AppLocalizations.of(context)!.errDepts);
      return;
    }
    if (_pickedBytes == null) {
      setState(() => _error = AppLocalizations.of(context)!.errPdf);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      _done = null;
    });
    try {
      // Native path when available; otherwise stage the picked bytes in
      // the system temp dir (Android content URIs have no file path).
      File file;
      File? staged;
      final p = _pickedPath;
      if (p != null && File(p).existsSync()) {
        file = File(p);
      } else {
        staged = await FilePickService.stageTemp(_pickedName!, _pickedBytes!);
        file = staged;
      }
      try {
        await ref.read(adminRepoProvider).broadcast(
              title: _title.text.trim(),
              categoryId: _categoryId!,
              departmentIds: _targets.toList(),
              pdfFile: file,
            );
      } finally {
        if (staged != null) await FilePickService.deleteStaged(staged);
      }
      _title.clear();
      _targets.clear();
      setState(() {
        _pickedName = null;
        _pickedBytes = null;
        _pickedPath = null;
        _done = AppLocalizations.of(context)!.sharedOk;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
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
            title: 'Share with departments',
            subtitle: 'FYI broadcast to your departments — read-only, skips the review queue.',
          ),
          const SizedBox(height: 14),
          if (_loading)
            const GovListSkeleton(rows: 3)
          else if (_error != null && _depts.isEmpty)
            GovErrorView(message: _error!, onRetry: _load)
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 672),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: context.gov.surface,
                  border: Border.all(color: context.gov.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppLocalizations.of(context)!.titleL, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.gov.ink2)),
                    const SizedBox(height: 6),
                    TextField(controller: _title, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.titleHint)),
                    const SizedBox(height: 16),
                    Text(AppLocalizations.of(context)!.catL, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.gov.ink2)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      key: ValueKey('bcat:$_categoryId:${_cats.length}'),
                      initialValue: _categoryId,
                      decoration: const InputDecoration(),
                      items: _cats
                          .map((c) => DropdownMenuItem(value: govMetaId(c), child: Text(govMetaName(c), style: const TextStyle(fontSize: 14))))
                          .toList(),
                      onChanged: (v) => setState(() => _categoryId = v),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(AppLocalizations.of(context)!.deptsL, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.gov.ink2)),
                        ),
                        TextButton(onPressed: _toggleAll, child: Text(_targets.length == _depts.length ? AppLocalizations.of(context)!.clearAllB : AppLocalizations.of(context)!.selectAll)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    DeptMultiSelect(
                      depts: _depts,
                      selected: _targets,
                      title: AppLocalizations.of(context)!.deptsL,
                      onChanged: (next) => setState(() {
                        _targets
                          ..clear()
                          ..addAll(next);
                      }),
                    ),
                    const SizedBox(height: 16),
                    Text(AppLocalizations.of(context)!.pdfL, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.gov.ink2)),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: _pickFile,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          border: Border.all(color: context.gov.border),
                          borderRadius: BorderRadius.circular(8),
                          color: context.gov.canvas,
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.attach_file, size: 18, color: context.gov.ink2),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _pickedBytes == null ? 'Choose PDF file… (up to 50 MB)' : (_pickedName ?? 'PDF'),
                                style: TextStyle(fontSize: 13, color: _pickedBytes == null ? context.gov.ink2 : context.gov.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: TextStyle(color: context.gov.danger, fontSize: 12)),
                    ],
                    if (_done != null) ...[
                      const SizedBox(height: 12),
                      Text(_done!, style: TextStyle(color: context.gov.positiveDeep, fontSize: 13)),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        GovButton.primary(
                          onPressed: _sending ? null : _send,
                          isLoading: _sending,
                          child: Text(_targets.isEmpty ? AppLocalizations.of(context)!.shareB : AppLocalizations.of(context)!.shareN(_targets.length)),
                        ),
                        const SizedBox(width: 12),
                        GovButton.secondary(onPressed: () => context.go('/admin/inbox'), child: Text(AppLocalizations.of(context)!.backInbox)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
