<?php

namespace App\Services;

use App\Models\AuditLog;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class AuditLogService
{
    public static function log(
        string $action,
        ?int $userId = null,
        ?int $documentId = null,
        ?int $documentVersionId = null,
        ?array $metadata = null,
        ?Request $request = null
    ): void {
        AuditLog::create([
            'user_id' => $userId,
            'action' => $action,
            'document_id' => $documentId,
            'document_version_id' => $documentVersionId,
            'timestamp' => now(),
            'ip_address' => $request?->ip(),
            'user_agent' => $request?->userAgent(),
            'request_id' => $request?->header('X-Request-ID') ?? (string) Str::uuid(),
            'metadata' => $metadata,
        ]);
    }
}
