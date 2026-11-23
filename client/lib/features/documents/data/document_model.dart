import 'package:flutter/foundation.dart';

@immutable
class DepartmentInfo {
  final int id;
  final String name;
  final String code;
  final int? sortOrder;
  final bool? isActive;

  const DepartmentInfo({
    required this.id,
    required this.name,
    required this.code,
    this.sortOrder,
    this.isActive,
  });

  factory DepartmentInfo.fromJson(Map<String, dynamic> j) => DepartmentInfo(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: j['name'] as String? ?? '',
        code: j['code'] as String? ?? '',
        sortOrder: (j['sort_order'] as num?)?.toInt(),
        isActive: j['is_active'] as bool?,
      );
}

@immutable
class CategoryInfo {
  final int id;
  final String name;
  final String code;
  final int? sortOrder;
  final bool? isActive;

  const CategoryInfo({
    required this.id,
    required this.name,
    required this.code,
    this.sortOrder,
    this.isActive,
  });

  factory CategoryInfo.fromJson(Map<String, dynamic> j) => CategoryInfo(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: j['name'] as String? ?? '',
        code: j['code'] as String? ?? '',
        sortOrder: (j['sort_order'] as num?)?.toInt(),
        isActive: j['is_active'] as bool?,
      );
}

@immutable
class UploaderInfo {
  final int id;
  final String name;
  final String email;

  const UploaderInfo({
    required this.id,
    required this.name,
    required this.email,
  });

  factory UploaderInfo.fromJson(Map<String, dynamic> j) => UploaderInfo(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: j['name'] as String? ?? '',
        email: j['email'] as String? ?? '',
      );
}

@immutable
class VersionInfo {
  final int id;
  final int versionNumber;
  final String originalFilename;
  final int fileSize;
  final String sha256;
  final String securityStatus;
  final DateTime uploadedAt;

  const VersionInfo({
    required this.id,
    required this.versionNumber,
    required this.originalFilename,
    required this.fileSize,
    required this.sha256,
    required this.securityStatus,
    required this.uploadedAt,
  });

  factory VersionInfo.fromJson(Map<String, dynamic> j) => VersionInfo(
        id: (j['id'] as num?)?.toInt() ?? 0,
        versionNumber: (j['version_number'] as num?)?.toInt() ?? 1,
        originalFilename: j['original_filename'] as String? ?? '',
        fileSize: (j['file_size'] as num?)?.toInt() ?? 0,
        sha256: j['sha256_hash'] as String? ?? '',
        // Never present an absent scan state as AVAILABLE: unknown stays
        // visibly unknown (the UI already renders non-AVAILABLE as a
        // warning) and the server still gates the actual file.
        securityStatus: j['security_status'] as String? ?? 'UNKNOWN',
        // A fixed epoch fallback, not DateTime.now(): a missing timestamp
        // must not sort as "just uploaded" and mask bad data.
        uploadedAt: DateTime.tryParse(j['uploaded_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

@immutable
class DocumentModel {
  final String publicId;
  final String documentNumber;
  final String title;
  final int departmentId;
  final int categoryId;
  final String status;
  final String? currentVersionId;
  final int? versionNumber;
  final String? originalFilename;
  final int? fileSize;
  final String? sha256;
  final String? securityStatus;
  final DateTime createdAt;
  final DateTime? submittedAt;
  final DateTime? deletedAt;
  final bool readByMe;

  final DepartmentInfo? department;
  final CategoryInfo? category;
  final UploaderInfo? uploader;
  final List<VersionInfo> versions;

  const DocumentModel({
    required this.publicId,
    required this.documentNumber,
    required this.title,
    required this.departmentId,
    required this.categoryId,
    required this.status,
    this.currentVersionId,
    this.versionNumber,
    this.originalFilename,
    this.fileSize,
    this.sha256,
    this.securityStatus,
    required this.createdAt,
    this.submittedAt,
    this.deletedAt,
    this.readByMe = false,
    this.department,
    this.category,
    this.uploader,
    this.versions = const [],
  });

  String get departmentName => department?.name ?? 'Department #$departmentId';
  String get categoryName => category?.name ?? 'Category #$categoryId';
  String get uploaderName => uploader?.name ?? 'Unknown';

  String get formattedSubmittedAt {
    if (submittedAt == null) return '-';
    final dt = submittedAt!.toLocal();
    return '${dt.month}/${dt.day}/${dt.year}';
  }

  factory DocumentModel.fromJson(Map<String, dynamic> j) {
    final curVer = j['current_version'] as Map<String, dynamic>?;
    final deptMap = j['department'] as Map<String, dynamic>?;
    final catMap = j['category'] as Map<String, dynamic>?;
    final upMap = j['uploader'] as Map<String, dynamic>?;
    final verList = j['versions'] as List?;
    // Backend sends versions oldest-first; UI shows latest on top.
    final versions = verList != null
        ? verList
            .whereType<Map<String, dynamic>>()
            .map(VersionInfo.fromJson)
            .toList()
        : <VersionInfo>[];
    versions.sort((a, b) => b.versionNumber.compareTo(a.versionNumber));

    return DocumentModel(
      // No numeric-id fallback: routes are bound by public_id, so the
      // numeric id would 404 everywhere and hide a malformed payload.
      publicId: j['public_id'] as String? ?? '',
      documentNumber: j['document_number'] as String? ?? '',
      title: j['title'] as String? ?? '',
      departmentId: (j['department_id'] as num?)?.toInt() ?? 0,
      categoryId: (j['category_id'] as num?)?.toInt() ?? 0,
      status: (j['status'] as String? ?? 'DRAFT').toUpperCase(),
      currentVersionId: j['current_version_id']?.toString() ?? curVer?['id']?.toString(),
      versionNumber: (curVer?['version_number'] as num?)?.toInt() ?? (j['version_number'] as num?)?.toInt() ?? 1,
      originalFilename: curVer?['original_filename'] as String? ?? j['original_filename'] as String?,
      fileSize: (curVer?['file_size'] as num?)?.toInt() ?? (j['file_size'] as num?)?.toInt(),
      sha256: curVer?['sha256_hash'] as String? ?? j['sha256'] as String?,
      securityStatus: curVer?['security_status'] as String? ?? j['security_status'] as String?,
      createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      submittedAt: j['submitted_at'] != null ? DateTime.tryParse(j['submitted_at'].toString()) : null,
      deletedAt: j['deleted_at'] != null ? DateTime.tryParse(j['deleted_at'].toString()) : null,
      readByMe: j['read_by_me'] as bool? ?? false,
      department: deptMap != null ? DepartmentInfo.fromJson(deptMap) : null,
      category: catMap != null ? CategoryInfo.fromJson(catMap) : null,
      uploader: upMap != null ? UploaderInfo.fromJson(upMap) : null,
      versions: versions,
    );
  }
}
