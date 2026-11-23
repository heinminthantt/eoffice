<?php

namespace App\Listeners;

use App\Events\DocumentSubmitted;
use App\Models\User;
use App\Models\Notification;
use App\Services\AuditLogService;
use Illuminate\Contracts\Queue\ShouldQueue;

/**
 * Queued (Redis, QUEUE_CONNECTION=redis): notification writes must not
 * block the submit web request that dispatched the event.
 */
class NotifyAdminDocumentSubmitted implements ShouldQueue
{
    public function handle(DocumentSubmitted $event): void
    {
        $document = $event->document;
        // Uploader sends only to their admin: notify admins assigned to this dept.
        $admins = User::where('role', 'admin')->where('is_active', true)
            ->whereHas('assignedDepartments', fn ($q) => $q->where('departments.id', $document->department_id))
            ->get();

        // One bulk insert instead of a create() per admin. insert() skips
        // model events, so public_id (normally set by the creating hook)
        // and timestamps are filled in explicitly.
        $now = now();
        $rows = $admins->map(fn ($admin) => [
            'public_id' => (string) \Illuminate\Support\Str::uuid(),
            'user_id' => $admin->id,
            'document_id' => $document->id,
            'document_version_id' => $document->current_version_id,
            'type' => 'DOCUMENT_SUBMITTED',
            'title' => 'New Document Submitted',
            'message' => "{$document->title} ({$document->document_number}) has been submitted by {$document->uploader->name}.",
            'is_read' => false,
            'read_at' => null,
            'created_at' => $now,
            'updated_at' => $now,
        ])->all();
        if ($rows) {
            Notification::insert($rows);
        }

        AuditLogService::log(
            'DOCUMENT_SUBMITTED',
            $document->uploader_id,
            $document->id,
            $document->current_version_id
        );
    }
}
