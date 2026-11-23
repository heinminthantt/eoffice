<?php

namespace App\Policies;

use App\Models\DocumentReview;
use App\Models\User;

class DocumentReviewPolicy
{
    public function view(User $user, DocumentReview $review): bool
    {
        $document = $review->document;
        if ($user->isAdmin()) {
            // Aligned with DocumentPolicy: admins only manage assigned departments.
            return $user->managesDepartment($document->department_id);
        }
        // Aligned with DocumentPolicy::view — owner, or department colleague
        // for broadcasts / submitted-flow documents. Drafts stay owner-only.
        return $user->id === $document->uploader_id
            || ($user->department_id === $document->department_id
                && ($document->is_broadcast
                    || in_array($document->status, ['SUBMITTED', 'UNDER_REVIEW', 'REVIEWED'], true)));
    }

    public function create(User $user): bool
    {
        return $user->isAdmin();
    }

    public function save(User $user, DocumentReview $review): bool
    {
        return $user->isAdmin() && $user->id === $review->reviewer_id;
    }
}
