<?php

namespace App\Http\Controllers;

use App\Models\Document;
use App\Models\DocumentVersion;
use App\Services\AuditLogService;
use App\Services\FileStorageService;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\StreamedResponse;

class FileController extends Controller
{
    private static function safeFilename(string $name, string $fallback = 'document.pdf'): string
    {
        $base = basename($name);
        $clean = preg_replace('/[^A-Za-z0-9._-]+/', '_', $base) ?: $fallback;
        return substr($clean, 0, 150);
    }

    public function viewOriginal(Request $request, Document $document, DocumentVersion $version)
    {
        $this->authorize('view', $document);

        if ($version->document_id !== $document->id) {
            abort(403);
        }

        if ($version->security_status !== 'AVAILABLE') {
            abort(403, 'File not available');
        }

        AuditLogService::log('DOCUMENT_VIEWED', $request->user()?->id, $document->id, $version->id);

        $stream = FileStorageService::stream($version->storage_path);
        $filename = self::safeFilename($version->original_filename);

        return new StreamedResponse(function () use ($stream) {
            fpassthru($stream);
        }, 200, [
            'Content-Type' => 'application/pdf',
            'Content-Disposition' => 'inline; filename="'.$filename.'"; filename*=UTF-8\'\''.rawurlencode($filename),
            'Cache-Control' => 'private, no-cache, must-revalidate',
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }

    public function viewReviewed(Request $request, Document $document)
    {
        $this->authorize('view', $document);

        $version = $document->currentVersion;
        if (!$version) {
            abort(404);
        }

        // Always the LATEST saved review for this version: an unordered
        // first() could keep serving a superseded review forever.
        $review = $document->reviews()
            ->where('document_version_id', $version->id)
            ->whereNotNull('saved_at')
            ->orderByDesc('saved_at')
            ->orderByDesc('id')
            ->first();

        if (!$review || !$review->reviewed_pdf_path
            || ($review->reviewed_pdf_status !== null && $review->reviewed_pdf_status !== 'GENERATED')) {
            abort(404, 'Reviewed PDF not available yet');
        }

        AuditLogService::log('DOCUMENT_DOWNLOADED', $request->user()?->id, $document->id, $version->id);

        $stream = FileStorageService::stream($review->reviewed_pdf_path);

        $filename = self::safeFilename('reviewed_'.$version->original_filename);
        return new StreamedResponse(function () use ($stream) {
            fpassthru($stream);
        }, 200, [
            'Content-Type' => 'application/pdf',
            'Content-Disposition' => 'inline; filename="'.$filename.'"; filename*=UTF-8\'\''.rawurlencode($filename),
            'Cache-Control' => 'private, no-cache, must-revalidate',
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }
}
