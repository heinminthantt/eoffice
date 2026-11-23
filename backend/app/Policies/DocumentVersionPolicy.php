<?php

namespace App\Policies;

use App\Models\DocumentVersion;
use App\Models\User;

class DocumentVersionPolicy
{
    public function view(User $user, DocumentVersion $version): bool
    {
        $document = $version->document;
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

    public function download(User $user, DocumentVersion $version): bool
    {
        if ($version->security_status !== 'AVAILABLE') {
            return false;
        }
        return $this->view($user, $version);
    }
}
