import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/providers.dart';
import '../../../core/files/file_pick_service.dart';
import '../../../core/security/encryption_service.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../notifications/data/notification_provider.dart';
import '../data/document_model.dart';

class DocumentDetailScreen extends ConsumerStatefulWidget {
  final String publicId;
  final DocumentModel? initial;
  const DocumentDetailScreen({super.key, required this.publicId, this.initial});

  @override
  ConsumerState<DocumentDetailScreen> createState() =>
      _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends ConsumerState<DocumentDetailScreen> {
  DocumentModel? _doc;
  bool _loading = true,
      _downloading = false,
      _submitting = false,
      _versionLoading = false,
      _reviewedLoading = false;
  bool _showVersionModal = false;
  String? _versionName;
  Uint8List? _versionBytes;
  String? _versionPath;
  String? _error;

  @override
  void initState() {
    super.initState();
    _doc = widget.initial;
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = ref.read(docRepoProvider);
      final raw = await repo.detailRaw(widget.publicId);
      final d = DocumentModel.fromJson(raw);
      if (!mounted) return;
      setState(() {
        _doc = d;
        _error = null;
      });
      // GET /documents/:id marks this doc's notifications read server-side —
      // refresh badges so Alerts/Inbox drop by one instead of going stale.
      // Deferred past the route transition: invalidating here rebuilt the
      // whole shell (sidebar, badges, content) mid-fade and visibly hitched
      // the incoming page.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (!mounted) return;
          ref.invalidate(notifPropsProvider);
          ref.invalidate(notifProvider);
          ref.invalidate(unreadCountProvider);
        });
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _currentVersionId => _doc?.currentVersionId ?? '1';

  Future<void> _openOriginal() async {
    if (_doc == null) return;
    setState(() => _downloading = true);
    try {
      final repo = ref.read(docRepoProvider);
      final bytes = await repo.downloadOriginal(
        widget.publicId,
        _currentVersionId,
        expectedSha256: _doc?.sha256,
      );
      if (!mounted) return;
      context.push(
        '/documents/${widget.publicId}/viewer',
        extra: {'bytes': bytes, 'title': _doc!.title},
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Open failed: $e')));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _openVersion(VersionInfo ver) async {
    if (_doc == null || _downloading) return;
    setState(() => _downloading = true);
    try {
      final repo = ref.read(docRepoProvider);
      final bytes = await repo.downloadOriginal(
        widget.publicId,
        ver.id.toString(),
        expectedSha256: ver.sha256.isEmpty ? null : ver.sha256,
      );
      if (!mounted) return;
      context.push(
        '/documents/${widget.publicId}/viewer',
        extra: {'bytes': bytes, 'title': '${_doc!.title} (v${ver.versionNumber})'},
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Open failed: $e')));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _openReviewed() async {
    if (_reviewedLoading) return; // no double-tap double-push
    setState(() => _reviewedLoading = true);
    try {
      final repo = ref.read(docRepoProvider);
      final bytes = await repo.downloadReviewed(widget.publicId);
      if (!mounted) return;
      context.push(
        '/documents/${widget.publicId}/viewer',
        extra: {'bytes': bytes, 'title': 'Reviewed - ${_doc!.title}'},
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Reviewed PDF not ready: $e')));
    } finally {
      if (mounted) setState(() => _reviewedLoading = false);
    }
  }

  Future<void> _submitDocument() async {
    setState(() => _submitting = true);
    try {
      await ref.read(docRepoProvider).submit(widget.publicId);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.submittedReview)));
      _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Submit failed: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickVersionFile() async {
    try {
      final picked = await FilePickService.pickPdf();
      if (picked == null) return;
      if (!EncryptionService.isValidPdfHeader(picked.bytes)) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.pdfBad)));
        return;
      }
      setState(() {
        _versionName = picked.name;
        _versionBytes = picked.bytes;
        _versionPath = picked.path;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception:', '').trim())),
        );
      }
    }
  }

  Future<void> _uploadVersion() async {
    if (_versionBytes == null) return;
    setState(() => _versionLoading = true);
    try {
      final p = _versionPath;
      final File file;
      File? staged;
      if (p != null && File(p).existsSync()) {
        file = File(p);
      } else {
        staged = await FilePickService.stageTemp(_versionName!, _versionBytes!);
        file = staged;
      }
      try {
        await ref.read(docRepoProvider).createVersion(widget.publicId, file);
      } finally {
        if (staged != null) await FilePickService.deleteStaged(staged);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.newVersionDone)));
      setState(() {
        _showVersionModal = false;
        _versionName = null;
        _versionBytes = null;
        _versionPath = null;
      });
      _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    } finally {
      if (mounted) setState(() => _versionLoading = false);
    }
  }

  Future<void> _askTrash() async {
    final t = context.gov;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.trashAskT,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: t.ink)),
        content: Text(
            AppLocalizations.of(context)!.trashDetailM((_doc!.title).toString()),
            style: TextStyle(fontSize: 13, color: t.ink2)),
        actions: [
          GovButton.secondary(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(AppLocalizations.of(context)!.cancelB)),
          GovButton.danger(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(AppLocalizations.of(context)!.trashB)),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(docRepoProvider).trash(widget.publicId);
      if (!mounted) return;
      context.go('/documents?status=TRASH');
    }
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB'];
    var i = 0;
    double b = bytes.toDouble();
    while (b >= 1024 && i < suffixes.length - 1) {
      b /= 1024;
      i++;
    }
    return '${b.toStringAsFixed(1)} ${suffixes[i]}';
  }

  String _formatDate(DateTime dt) {
    return '${dt.month}/${dt.day}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    if (_loading && _doc == null) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(48),
              child: CircularProgressIndicator(color: t.accent)));
    }
    if (_doc == null) {
      return Center(child: Text(_error ?? AppLocalizations.of(context)!.docNotFound));
    }

    final doc = _doc!;
    final isDraft = doc.status == 'DRAFT';
    final isReviewed = doc.status == 'REVIEWED';
    // Backend policy: only the owning uploader may upload a new version.
    final isAdmin = ref.watch(roleProvider).valueOrNull == 'admin';

    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        GovButton.secondary(
          onPressed: _downloading ? null : _openOriginal,
          isLoading: _downloading,
          child: Text(AppLocalizations.of(context)!.viewOriginal),
        ),
        if (isReviewed)
          GovButton.primary(
            onPressed: _reviewedLoading ? null : _openReviewed,
            isLoading: _reviewedLoading,
            child: Text(AppLocalizations.of(context)!.viewReviewed),
          ),
        if (isDraft)
          GovButton.secondary(
            onPressed: () => context.go('/documents/${widget.publicId}/edit', extra: doc),
            child: Text(AppLocalizations.of(context)!.editDraftT),
          ),
        GovButton.danger(
          onPressed: _askTrash,
          child: Text(AppLocalizations.of(context)!.trashB),
        ),
        if (isDraft)
          GovButton.primary(
            onPressed: _submitting ? null : _submitDocument,
            isLoading: _submitting,
            child: Text(AppLocalizations.of(context)!.submitReview),
          ),
        if (isReviewed && !isAdmin)
          GovButton.secondary(
            onPressed: () => setState(() => _showVersionModal = true),
            child: Text(AppLocalizations.of(context)!.uploadNewVersion),
          ),
      ],
    );

    return ColoredBox(
      color: t.canvas,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Flat back affordance + breadcrumb
          Row(
            children: [
              Material(
                color: t.surface,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: () => context.go('/documents'),
                  borderRadius: BorderRadius.circular(6),
                  // 44px tap target around the unchanged 30px visual box.
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          border: Border.all(color: t.border),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(Icons.chevron_left_rounded, color: t.ink2, size: 20),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(AppLocalizations.of(context)!.navDocuments, style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 14),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doc.title, style: Theme.of(context).textTheme.displaySmall?.copyWith(fontSize: 20)),
                    const SizedBox(height: 3),
                    Text(doc.documentNumber, style: govMonoStyle.copyWith(fontSize: 12, color: t.ink3)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              GovStatusBadge(status: doc.status),
            ],
          ),
          const SizedBox(height: 14),

          // YouTrack issue layout: content + version history on the left,
          // properties panel on the right (stacked on narrow widths).
          LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth >= 860;
              final left = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  actions,
                  const SizedBox(height: 20),
                  _versionHistory(doc),
                ],
              );
              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [left, const SizedBox(height: 14), _propertiesPanel(doc)],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 16),
                  SizedBox(width: 268, child: _propertiesPanel(doc)),
                ],
              );
            },
          ),

          // Upload New Version Modal mirroring Documents/Show.vue:132-146
          if (_showVersionModal) _buildVersionModal(),
        ],
        ),
      ),
    );
  }

  Widget _panel({required String? title, required Widget child}) {
    final t = context.gov;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            GovSectionLabel(title),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }

  Widget _versionHistory(DocumentModel doc) {
    final t = context.gov;
    return _panel(
      title: 'Version History',
      child: doc.versions.isEmpty
          ? Text(AppLocalizations.of(context)!.noVersions, style: TextStyle(color: t.ink2, fontSize: 13))
          : LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= 700;

                if (!isDesktop) {
                  // Mobile version cards
                  return Column(
                    children: doc.versions.map((ver) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: t.border),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('v${ver.versionNumber}', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: t.ink)),
                                Text(
                                  ver.securityStatus,
                                  style: TextStyle(
                                    color: ver.securityStatus == 'AVAILABLE' ? t.positive : t.warning,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(ver.originalFilename, style: TextStyle(fontSize: 12.5, color: t.ink2)),
                            const SizedBox(height: 2),
                            Text('${_formatBytes(ver.fileSize)} · ${_formatDate(ver.uploadedAt)}',
                                style: TextStyle(fontSize: 11.5, color: t.ink3)),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () => _openVersion(ver),
                              child: Text(
                                AppLocalizations.of(context)!.openArrow,
                                style: TextStyle(color: t.accentDeep, fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                }

                return Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: t.border),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(1.0),
                      1: FlexColumnWidth(2.5),
                      2: FlexColumnWidth(1.0),
                      3: FlexColumnWidth(1.2),
                      4: FlexColumnWidth(1.0),
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(
                          color: t.muted,
                          border: Border(bottom: BorderSide(color: t.border)),
                        ),
                        children: [
                          _VerTableHeader(AppLocalizations.of(context)!.vhVersion),
                          _VerTableHeader(AppLocalizations.of(context)!.vhFile),
                          _VerTableHeader(AppLocalizations.of(context)!.vhSize),
                          _VerTableHeader(AppLocalizations.of(context)!.vhUploaded),
                          _VerTableHeader(AppLocalizations.of(context)!.vhStatus),
                        ],
                      ),
                      ...doc.versions.map(
                        (ver) => TableRow(
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: t.border)),
                          ),
                          children: [
                            _VerTableCell(InkWell(
                                onTap: () => _openVersion(ver),
                                child: Text('v${ver.versionNumber} →',
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: t.accentDeep)))),
                            _VerTableCell(Text(ver.originalFilename,
                                style: TextStyle(fontSize: 12.5, color: t.ink))),
                            _VerTableCell(Text(_formatBytes(ver.fileSize),
                                style: TextStyle(fontSize: 12.5, color: t.ink2))),
                            _VerTableCell(Text(_formatDate(ver.uploadedAt),
                                style: TextStyle(fontSize: 12.5, color: t.ink2))),
                            _VerTableCell(
                              Text(
                                ver.securityStatus,
                                style: TextStyle(
                                  color: ver.securityStatus == 'AVAILABLE' ? t.positive : t.warning,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _propertiesPanel(DocumentModel doc) {
    return _panel(
      title: 'Properties',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaField(AppLocalizations.of(context)!.deptH, doc.departmentName),
          _metaField(AppLocalizations.of(context)!.metaCategory, doc.categoryName),
          _metaField(AppLocalizations.of(context)!.metaUploader, doc.uploaderName),
          _metaField(AppLocalizations.of(context)!.metaVersion, 'v${doc.versionNumber ?? 1}'),
        ],
      ),
    );
  }

  Widget _buildVersionModal() {
    final t = context.gov;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Upload New Version',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: t.ink),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _pickVersionFile,
                  child: Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: t.border),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  child: Text(
                    _versionBytes == null
                        ? AppLocalizations.of(context)!.choosePdf
                        : '${_versionName ?? 'PDF'} (${_formatBytes(_versionBytes!.length)})',
                    style: TextStyle(
                      fontSize: 13,
                      color: _versionBytes == null ? t.ink3 : t.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GovButton.secondary(
                    onPressed: () => setState(() {
                      _showVersionModal = false;
                      _versionName = null;
                      _versionBytes = null;
                      _versionPath = null;
                    }),
                    child: Text(AppLocalizations.of(context)!.cancelB),
                  ),
                  const SizedBox(width: 8),
                  GovButton.primary(
                    onPressed: _versionBytes == null || _versionLoading
                        ? null
                        : _uploadVersion,
                    isLoading: _versionLoading,
                    child: Text(AppLocalizations.of(context)!.uploadB),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaField(String label, String value) {
    final t = context.gov;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: t.ink3, letterSpacing: 0.6),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: t.ink),
          ),
        ],
      ),
    );
  }
}

class _VerTableHeader extends StatelessWidget {
  final String text;
  const _VerTableHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
            fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: context.gov.ink3),
      ),
    );
  }
}

class _VerTableCell extends StatelessWidget {
  final Widget child;
  const _VerTableCell(this.child);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: child,
    );
  }
}
