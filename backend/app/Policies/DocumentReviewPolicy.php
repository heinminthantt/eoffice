<?php

namespace App\Policies;

use App\Models\DocumentReview;
use App\Models\User;

class DocumentReviewPolicy
{
    public function view(User $user, DocumentReview $review): bool
    {
        if ($user->isAdmin()) {
            return true;
        }
        return $user->department_id === $review->document->department_id;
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
