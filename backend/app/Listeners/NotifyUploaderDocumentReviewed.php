<?php

namespace App\Listeners;

use App\Events\DocumentReviewed;
use App\Models\Notification;
use App\Services\AuditLogService;
use Illuminate\Contracts\Queue\ShouldQueue;

/**
 * Queued (Redis, QUEUE_CONNECTION=redis): notification writes must not
 * block the review web request that dispatched the event.
 */
class NotifyUploaderDocumentReviewed implements ShouldQueue
{
    public function handle(DocumentReviewed $event): void
    {
        $review = $event->review;
        $document = $review->document;

        Notification::create([
            'user_id' => $document->uploader_id,
            'document_id' => $document->id,
            'document_version_id' => $review->document_version_id,
            'type' => 'DOCUMENT_REVIEWED',
            'title' => 'Document Reviewed',
            'message' => "Your document {$document->title} ({$document->document_number}) has been reviewed.",
        ]);

        AuditLogService::log(
            'DOCUMENT_REVIEWED',
            $review->reviewer_id,
            $document->id,
            $review->document_version_id
        );
    }
}
