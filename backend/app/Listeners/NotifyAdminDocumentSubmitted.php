<?php

namespace App\Listeners;

use App\Events\DocumentSubmitted;
use App\Models\User;
use App\Models\Notification;
use App\Services\AuditLogService;

class NotifyAdminDocumentSubmitted
{
    public function handle(DocumentSubmitted $event): void
    {
        $document = $event->document;
        // Uploader sends only to their admin: notify admins assigned to this dept.
        $admins = User::where('role', 'admin')->where('is_active', true)
            ->whereHas('assignedDepartments', fn ($q) => $q->where('departments.id', $document->department_id))
            ->get();

        foreach ($admins as $admin) {
            Notification::create([
                'user_id' => $admin->id,
                'document_id' => $document->id,
                'document_version_id' => $document->current_version_id,
                'type' => 'DOCUMENT_SUBMITTED',
                'title' => 'New Document Submitted',
                'message' => "{$document->title} ({$document->document_number}) has been submitted by {$document->uploader->name}.",
            ]);
        }

        AuditLogService::log(
            'DOCUMENT_SUBMITTED',
            $document->uploader_id,
            $document->id,
            $document->current_version_id
        );
    }
}
