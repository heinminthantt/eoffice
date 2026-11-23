import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/providers.dart';
import '../../../core/files/file_pick_service.dart';
import '../../../core/security/encryption_service.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';

class DocumentCreateScreen extends ConsumerStatefulWidget {
  const DocumentCreateScreen({super.key});

  @override
  ConsumerState<DocumentCreateScreen> createState() =>
      _DocumentCreateScreenState();
}

class _DocumentCreateScreenState extends ConsumerState<DocumentCreateScreen> {
  final _title = TextEditingController();
  String? _categoryId;
  String? _pickedName;
  Uint8List? _pickedBytes;
  String? _pickedPath;
  bool _saving = false;
  String? _error;
  List<Map<String, dynamic>> _cats = [];

  @override
  void initState() {
    super.initState();
    _loadMeta();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _loadMeta() async {
    try {
      final repo = ref.read(docRepoProvider);
      final meta = await repo.filterMeta();
      final c = meta.categories;
      if (!mounted) return;
      setState(() {
        _cats = c;
        _categoryId = c.isNotEmpty ? govMetaId(c.first) : null;
      });
    } catch (e) {
      if (kDebugMode) debugPrint('Create screen meta load failed: $e');
    }
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePickService.pickPdf();
      if (picked == null) return;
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
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
    }
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = AppLocalizations.of(context)!.titleReq);
      return;
    }
    if (_categoryId == null) {
      setState(() => _error = AppLocalizations.of(context)!.catReq);
      return;
    }
    if (_pickedBytes == null) {
      setState(() => _error = AppLocalizations.of(context)!.pdfReq);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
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
        await ref.read(docRepoProvider).upload(
              title: _title.text.trim(),
              categoryId: _categoryId!,
              pdfFile: file,
            );
      } finally {
        if (staged != null) await FilePickService.deleteStaged(staged);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.savedDraftM)),
      );
      context.go('/documents');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 40),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GovPageHeader(
          title: 'New Document',
          subtitle: 'Fill in the details and attach your PDF.',
        ),
        const SizedBox(height: 18),

        // Form Card
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 672), // max-w-2xl
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title Field
                Text(
                  AppLocalizations.of(context)!.docTitleL,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.ink2),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _title,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context)!.docTitleHint,
                  ),
                ),
                const SizedBox(height: 20),

                // Category Field
                Text(
                  AppLocalizations.of(context)!.catL,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.ink2),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  // initialValue is init-only: the key re-creates the field
                  // when the selection (or the loaded list) changes, so the
                  // dropdown tracks state instead of sticking on "nothing".
                  key: ValueKey('cat:$_categoryId:${_cats.length}'),
                  initialValue: _categoryId,
                  decoration: const InputDecoration(),
                  items: _cats.map((c) {
                    return DropdownMenuItem(
                      value: govMetaId(c),
                      child: Text(govMetaName(c),
                          style: const TextStyle(fontSize: 14)),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 20),

                // Department is fixed server-side: goes to your admin.
                Consumer(
                  builder: (context, ref, _) {
                    final dept = ref.watch(userDeptProvider).valueOrNull;
                    final tt = context.gov;
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: tt.accentSoft,
                        border: Border.all(color: tt.accentSoftStrong),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_outlined, size: 16, color: tt.accentDeep),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              dept != null && dept.isNotEmpty
                                  ? AppLocalizations.of(context)!.goesTo(dept)
                                  : AppLocalizations.of(context)!.goesToUnknown,
                              style: TextStyle(fontSize: 12.5, color: tt.ink2),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),

                // PDF File Picker
                Text(
                  AppLocalizations.of(context)!.pdfL,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.ink2),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: _pickFile,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: t.border),
                      borderRadius: BorderRadius.circular(6),
                      color: t.muted,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.attach_file,
                            size: 16, color: t.ink3),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _pickedBytes == null
                                ? 'Choose PDF file… (up to 50 MB)'
                                : '${_pickedName ?? 'PDF'} (${(_pickedBytes!.length / 1024 / 1024).toStringAsFixed(1)} MB)',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: _pickedBytes == null ? t.ink3 : t.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: TextStyle(color: t.danger, fontSize: 12.5)),
                ],

                const SizedBox(height: 24),

                // Action buttons mirroring Documents/Create.vue:48-55
                Row(
                  children: [
                    GovButton.primary(
                      onPressed: _saving ? null : _submit,
                      isLoading: _saving,
                      child: Text(AppLocalizations.of(context)!.saveDraftB),
                    ),
                    const SizedBox(width: 12),
                    GovButton.secondary(
                      onPressed: () => context.go('/documents'),
                      child: Text(AppLocalizations.of(context)!.cancelB),
                    ),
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
