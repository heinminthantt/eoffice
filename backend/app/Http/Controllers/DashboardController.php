<?php

namespace App\Http\Controllers;

use App\Models\Document;
use App\Models\Notification;
use Illuminate\Support\Facades\Auth;
use Inertia\Inertia;

class DashboardController extends Controller
{
    public function index()
    {
        $user = Auth::user();

        // Admins land directly on their work queue — stats live there now.
        if ($user->isAdmin()) {
            return redirect()->route('admin.inbox');
        }

        // System admins manage accounts, never documents.
        if ($user->isSystemAdmin()) {
            return redirect()->route('admin.users.index');
        }

        $stats = [
            'my_documents' => Document::where('uploader_id', $user->id)->count(),
            'drafts' => Document::where('uploader_id', $user->id)->where('status', 'DRAFT')->count(),
            'under_review' => Document::where('uploader_id', $user->id)->where('status', 'UNDER_REVIEW')->count(),
            'reviewed' => Document::where('uploader_id', $user->id)->where('status', 'REVIEWED')->count(),
            'unread_notifications' => $user->notifications()->where('is_read', false)->count(),
        ];

        $recentDocuments = Document::with(['category', 'currentVersion'])
            ->where('uploader_id', $user->id)
            ->orderByDesc('created_at')
            ->limit(5)
            ->get();

        return Inertia::render('Dashboard', [
            'stats' => $stats,
            'recentDocuments' => $recentDocuments,
        ]);
    }
}
