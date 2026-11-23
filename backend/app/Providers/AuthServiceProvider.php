<?php

namespace App\Providers;

use App\Models\Document;
use App\Models\DocumentVersion;
use App\Models\DocumentReview;
use App\Models\Notification;
use App\Policies\DocumentPolicy;
use App\Policies\DocumentVersionPolicy;
use App\Policies\DocumentReviewPolicy;
use App\Policies\NotificationPolicy;
use Illuminate\Foundation\Support\Providers\AuthServiceProvider as ServiceProvider;

class AuthServiceProvider extends ServiceProvider
{
    protected $policies = [
        Document::class => DocumentPolicy::class,
        DocumentVersion::class => DocumentVersionPolicy::class,
        DocumentReview::class => DocumentReviewPolicy::class,
        Notification::class => NotificationPolicy::class,
    ];

    public function boot(): void
    {
        \Illuminate\Support\Facades\Gate::define('access-admin', function ($user) {
            return $user->isAdmin() && $user->is_active;
        });
        // System admin: accounts + department assignments only. Deliberately
        // NOT an admin — no inbox, no review queue (least privilege).
        \Illuminate\Support\Facades\Gate::define('access-system', function ($user) {
            return $user->isSystemAdmin() && $user->is_active;
        });
    }
}
