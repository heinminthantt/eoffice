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

class ProcessReviewedPdf implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public function __construct(public int $reviewId) {}

    public function handle(): void
    {
        $review = DocumentReview::find($this->reviewId);
        if (!$review) {
            return;
        }

        $result = PdfProcessingService::generateReviewedPdf($review);

        $review->update([
            'reviewed_pdf_path' => $result['path'],
            'reviewed_pdf_hash' => $result['hash'],
        ]);

        AuditLogService::log(
            'REVIEW_PDF_GENERATED',
            $review->reviewer_id,
            $review->document_id,
            $review->document_version_id,
            ['review_id' => $review->id]
        );
    }
}
