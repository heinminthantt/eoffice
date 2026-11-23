<?php

namespace App\Policies;

use App\Models\DocumentVersion;
use App\Models\User;

class DocumentVersionPolicy
{
    public function view(User $user, DocumentVersion $version): bool
    {
        if ($user->isAdmin()) {
            return true;
        }
        return $user->department_id === $version->document->department_id;
    }

    public function download(User $user, DocumentVersion $version): bool
    {
        if ($version->security_status !== 'AVAILABLE') {
            return false;
        }
        if ($user->isAdmin()) {
            return true;
        }
        return $user->department_id === $version->document->department_id;
    }
}
