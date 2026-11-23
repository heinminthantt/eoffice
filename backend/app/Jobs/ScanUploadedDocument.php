<?php

namespace App\Jobs;

use App\Models\DocumentVersion;
use App\Services\VirusScanService;
use App\Services\FileStorageService;
use App\Services\AuditLogService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Log;

class ScanUploadedDocument implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    /**
     * Bounds the whole scan: worst case inside is a 5s connect + 10s read
     * against ClamAV, so 60s is generous headroom, not a tightrope.
     */
    public int $timeout = 60;

    public int $tries = 3;

    /** Statuses from which a (re)scan may start. Terminal states are final. */
    private const SCANNABLE = ['QUARANTINED', 'SCANNING'];

    public function __construct(public int $versionId) {}

    public function handle(): void
    {
        $version = DocumentVersion::find($this->versionId);
        if (!$version) {
            return;
        }

        // Idempotency: a duplicate dispatch or a retry after success must
        // not re-scan (or worse, re-move) an already-decided version.
        if (!in_array($version->security_status, self::SCANNABLE, true)) {
            return;
        }

        $version->update(['security_status' => 'SCANNING']);

        $path = FileStorageService::getPath($version->storage_path);
        $result = VirusScanService::scan($path);

        if ($result['status'] === 'AVAILABLE') {
            // Move out of quarantine into permanent private storage
            $permanentPath = FileStorageService::moveFromQuarantine($version->storage_path);
            $version->update([
                'security_status' => 'AVAILABLE',
                'storage_path' => $permanentPath,
            ]);
        } else {
            $version->update(['security_status' => $result['status']]);
        }

        AuditLogService::log(
            'DOCUMENT_SCANNED',
            $version->uploaded_by,
            $version->document_id,
            $version->id,
            ['status' => $result['status'], 'threats' => $result['threats']]
        );

        if ($result['status'] === 'REJECTED_BY_SECURITY_SCAN') {
            Log::warning('Document rejected by security scan', [
                'version_id' => $version->id,
                'threats' => $result['threats'],
            ]);
        }
    }

    public function failed(\Throwable $exception): void
    {
        $version = DocumentVersion::find($this->versionId);
        if (!$version) {
            return;
        }

        // Never strand a version in SCANNING: return it to QUARANTINED,
        // from which `php artisan documents:rescan <id>` (or --stuck) can
        // requeue it. Terminal states are left untouched.
        if ($version->security_status === 'SCANNING') {
            $version->update(['security_status' => 'QUARANTINED']);
        }

        Log::error('Document scan job failed; version returned to quarantine for rescan', [
            'version_id' => $version->id,
            'error' => $exception->getMessage(),
        ]);

        AuditLogService::log(
            'DOCUMENT_SCAN_FAILED',
            $version->uploaded_by,
            $version->document_id,
            $version->id,
            ['error' => $exception->getMessage()]
        );
    }
}
