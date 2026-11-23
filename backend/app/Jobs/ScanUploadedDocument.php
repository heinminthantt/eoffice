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

    public int $tries = 2;

    public function __construct(public int $versionId) {}

    public function handle(): void
    {
        $version = DocumentVersion::find($this->versionId);
        if (!$version) {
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
}
