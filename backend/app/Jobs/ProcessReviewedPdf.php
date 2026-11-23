<?php

namespace App\Jobs;

use App\Models\DocumentReview;
use App\Services\PdfProcessingService;
use App\Services\AuditLogService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Log;

class ProcessReviewedPdf implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public int $tries = 3;

    public int $timeout = 120;

    public function __construct(public int $reviewId) {}

    public function handle(): void
    {
        $review = DocumentReview::find($this->reviewId);
        if (!$review) {
            return;
        }

        $result = PdfProcessingService::generateReviewedPdf($review);

        if (($result['status'] ?? 'GENERATED') !== 'GENERATED') {
            // Flattening failed: record the failure explicitly and serve
            // nothing, instead of passing the original off as reviewed.
            $review->update([
                'reviewed_pdf_path' => null,
                'reviewed_pdf_hash' => null,
                'reviewed_pdf_status' => 'FAILED',
            ]);

            AuditLogService::log(
                'REVIEW_PDF_GENERATION_FAILED',
                $review->reviewer_id,
                $review->document_id,
                $review->document_version_id,
                ['review_id' => $review->id, 'error' => $result['error'] ?? 'unknown']
            );

            return;
        }

        $review->update([
            'reviewed_pdf_path' => $result['path'],
            'reviewed_pdf_hash' => $result['hash'],
            'reviewed_pdf_status' => 'GENERATED',
        ]);

        AuditLogService::log(
            'REVIEW_PDF_GENERATED',
            $review->reviewer_id,
            $review->document_id,
            $review->document_version_id,
            ['review_id' => $review->id]
        );
    }

    public function failed(\Throwable $exception): void
    {
        $review = DocumentReview::find($this->reviewId);
        if (!$review) {
            return;
        }

        $review->update([
            'reviewed_pdf_path' => null,
            'reviewed_pdf_hash' => null,
            'reviewed_pdf_status' => 'FAILED',
        ]);

        Log::error('Reviewed PDF job failed', [
            'review_id' => $review->id,
            'error' => $exception->getMessage(),
        ]);

        AuditLogService::log(
            'REVIEW_PDF_GENERATION_FAILED',
            $review->reviewer_id,
            $review->document_id,
            $review->document_version_id,
            ['review_id' => $review->id, 'error' => $exception->getMessage()]
        );
    }
}
