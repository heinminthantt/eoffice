<?php

namespace App\Policies;

use App\Models\Document;
use App\Models\User;

class DocumentPolicy
{
    public function view(User $user, Document $document): bool
    {
        if ($user->isAdmin()) {
            // Old admins lose access the moment departments are reassigned.
            return $user->managesDepartment($document->department_id);
        }
        // Submitter flow: owner can always view. Department colleagues only
        // see what DocumentController::index shows them: broadcasts to their
        // department, plus submitted-flow documents (SUBMITTED / UNDER_REVIEW
        // / REVIEWED). Drafts belong to the uploader alone.
        return $user->id === $document->uploader_id
            || ($user->department_id === $document->department_id
                && ($document->is_broadcast
                    || in_array($document->status, ['SUBMITTED', 'UNDER_REVIEW', 'REVIEWED'], true)));
    }

    public function upload(User $user): bool
    {
        return $user->isUploader() && $user->is_active;
    }

    public function create(User $user): bool
    {
        return $user->isUploader() && $user->is_active;
    }

    public function update(User $user, Document $document): bool
    {
        if (!$user->isUploader()) {
            return false;
        }
        return $user->id === $document->uploader_id
            && $document->status === 'DRAFT';
    }

    public function submit(User $user, Document $document): bool
    {
        if (!$user->isUploader()) {
            return false;
        }
        return $user->id === $document->uploader_id
            && $document->status === 'DRAFT';
    }

    public function review(User $user, Document $document): bool
    {
        if (!$user->isAdmin()) {
            return false;
        }
        return $user->managesDepartment($document->department_id)
            && in_array($document->status, ['SUBMITTED', 'UNDER_REVIEW']);
    }

    /**
     * Admins may always OPEN the review workspace; for REVIEWED documents it
     * runs read-only (annotations visible, editing disabled).
     */
    public function openReview(User $user, Document $document): bool
    {
        if (!$user->isAdmin()) {
            return false;
        }
        return $user->managesDepartment($document->department_id)
            && in_array($document->status, ['SUBMITTED', 'UNDER_REVIEW', 'REVIEWED']);
    }

    public function download(User $user, Document $document): bool
    {
        if ($user->isAdmin()) {
            return $user->managesDepartment($document->department_id);
        }
        // Same scoping as view(): no draft downloads by department colleagues.
        return $user->id === $document->uploader_id
            || ($user->department_id === $document->department_id
                && ($document->is_broadcast
                    || in_array($document->status, ['SUBMITTED', 'UNDER_REVIEW', 'REVIEWED'], true)));
    }

    public function createVersion(User $user, Document $document): bool
    {
        if (!$user->isUploader()) {
            return false;
        }
        return $user->id === $document->uploader_id
            && $document->status === 'REVIEWED';
    }

    public function trash(User $user, Document $document): bool
    {
        if ($user->isAdmin()) {
            return $user->managesDepartment($document->department_id);
        }
        return $user->isUploader() && $user->id === $document->uploader_id;
    }

    public function restore(User $user, Document $document): bool
    {
        if ($user->isAdmin()) {
            return $user->managesDepartment($document->department_id);
        }
        return $user->isUploader() && $user->id === $document->uploader_id;
    }

    /**
     * Permanent deletion. Deliberately restricted to admins — uploaders get
     * the recoverable trash instead.
     */
    public function deleteForever(User $user, Document $document): bool
    {
        return $user->isAdmin() && $user->managesDepartment($document->department_id);
    }

    public function viewHistory(User $user, Document $document): bool
    {
        if ($user->isAdmin()) {
            return $user->managesDepartment($document->department_id);
        }
        // Same scoping as view(): no draft history for department colleagues.
        return $user->id === $document->uploader_id
            || ($user->department_id === $document->department_id
                && ($document->is_broadcast
                    || in_array($document->status, ['SUBMITTED', 'UNDER_REVIEW', 'REVIEWED'], true)));
    }
}
