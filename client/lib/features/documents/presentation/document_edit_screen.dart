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
import '../data/document_model.dart';

class DocumentEditScreen extends ConsumerStatefulWidget {
  final String publicId;
  final DocumentModel? initial;
  const DocumentEditScreen({super.key, required this.publicId, this.initial});

  @override
  ConsumerState<DocumentEditScreen> createState() => _DocumentEditScreenState();
}

class _DocumentEditScreenState extends ConsumerState<DocumentEditScreen> {
  late final TextEditingController _title;
  String? _categoryId;
  String? _pickedName;
  Uint8List? _pickedBytes;
  String? _pickedPath;
  List<Map<String, dynamic>> _cats = [];
  bool _saving = false;
  String? _error;
  DocumentModel? _doc;

  @override
  void initState() {
    super.initState();
    _doc = widget.initial;
    _title = TextEditingController(text: widget.initial?.title ?? '');
    _categoryId = widget.initial?.categoryId.toString();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final repo = ref.read(docRepoProvider);
      final r = await repo.detailRaw(widget.publicId);
      final d = DocumentModel.fromJson(r);
      final meta = await repo.filterMeta();
      final c = meta.categories;
      if (!mounted) return;
      setState(() {
        _doc = d;
        if (_title.text.isEmpty) _title.text = d.title;
        _categoryId ??= d.categoryId.toString();
        _cats = c;
      });
    } catch (e) {
      if (kDebugMode) debugPrint('Edit screen load failed: $e');
    }
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePickService.pickPdf();
      if (picked == null) return;
      if (!EncryptionService.isValidPdfHeader(picked.bytes)) {
        setState(() => _error = AppLocalizations.of(context)!.pdfBad);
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

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = AppLocalizations.of(context)!.titleRequired);
      return;
    }
    setState(() => _saving = true);
    try {
      File? file;
      File? staged;
      if (_pickedBytes != null) {
        final p = _pickedPath;
        if (p != null && File(p).existsSync()) {
          file = File(p);
        } else {
          staged = await FilePickService.stageTemp(_pickedName!, _pickedBytes!);
          file = staged;
        }
      }
      try {
        await ref.read(docRepoProvider).update(
              widget.publicId,
              title: _title.text.trim(),
              categoryId: _categoryId,
              pdfFile: file,
            );
      } finally {
        if (staged != null) await FilePickService.deleteStaged(staged);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.changesSavedM)));
      context.go('/documents/${widget.publicId}');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final docNum = _doc?.documentNumber ?? '';
    final currentFile = _doc?.originalFilename ?? '';

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 40),
      child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 672), // max-w-2xl
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Material(
                color: t.surface,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: () => context.go('/documents/${widget.publicId}'),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    width: 30, height: 30,
                    decoration: BoxDecoration(
                      border: Border.all(color: t.border),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(Icons.chevron_left_rounded, color: t.ink2, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppLocalizations.of(context)!.editDraftT, style: Theme.of(context).textTheme.headlineSmall),
                    if (docNum.isNotEmpty)
                      Text(
                        docNum,
                        style: govMonoStyle.copyWith(fontSize: 12, color: t.ink3),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Edit Form Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)!.docTitleL,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.ink2),
                ),
                const SizedBox(height: 6),
                TextField(
                    controller: _title, decoration: const InputDecoration()),
                const SizedBox(height: 20),
                Text(
                  AppLocalizations.of(context)!.catL,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.ink2),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  key: ValueKey('cat:$_categoryId:${_cats.length}'),
                  initialValue:
                      _cats.any((c) => govMetaId(c) == _categoryId)
                          ? _categoryId
                          : null,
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
                Row(
                  children: [
                    Text(AppLocalizations.of(context)!.replacePdf,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.ink2)),
                    Text(AppLocalizations.of(context)!.optionalT,
                        style: TextStyle(fontSize: 12.5, color: t.ink3)),
                  ],
                ),
                if (currentFile.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(AppLocalizations.of(context)!.currentFile(currentFile),
                      style: TextStyle(fontSize: 12, color: t.ink2)),
                ],
                const SizedBox(height: 8),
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
                                ? 'Choose replacement PDF…'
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
                Row(
                  children: [
                    GovButton.primary(
                      onPressed: _saving ? null : _save,
                      isLoading: _saving,
                      child: Text(AppLocalizations.of(context)!.saveChangesB),
                    ),
                    const SizedBox(width: 12),
                    GovButton.secondary(
                      onPressed: () =>
                          context.go('/documents/${widget.publicId}'),
                      child: Text(AppLocalizations.of(context)!.cancelB),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}
