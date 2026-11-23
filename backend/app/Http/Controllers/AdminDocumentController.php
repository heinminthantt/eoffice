<?php

namespace App\Http\Controllers;

use App\Models\Document;
use App\Models\Category;
use App\Models\Department;
use Illuminate\Http\Request;
use Inertia\Inertia;

class AdminDocumentController extends Controller
{
    public function inbox(Request $request)
    {
        // Server-paginated JSON mode (Batch 11, P-1 remainder): a JSON
        // client that sends any of search/page/per_page gets one page of
        // documents plus global counts, instead of the whole inbox.
        // Callers that send none of those params (web Inertia, older app
        // builds) keep the exact legacy response below, byte for byte.
        if ($request->wantsJson() && $request->hasAny(['search', 'page', 'per_page'])) {
            return $this->inboxPaginated($request);
        }

        $user = $request->user();
        $categoryFilter = $request->input('category');
        $departmentFilter = $request->input('department');
        $view = $request->input('view') === 'archive' ? 'archive' : 'action';

        // Flexible assignment: admin sees ONLY their departments.
        // Unassigned admin (or old admin after reassignment) sees nothing.
        $assignedIds = $user->assignedDepartments()->pluck('departments.id')->all();

        // "Action needed" = work awaiting a decision; "Archive" = finished reviews.
        $statuses = $view === 'archive' ? ['REVIEWED'] : ['SUBMITTED', 'UNDER_REVIEW'];

        $baseQuery = Document::with(['category', 'department', 'uploader', 'currentVersion'])
            ->whereIn('status', $statuses)
            ->whereIn('department_id', $assignedIds);

        // Badge counts are always computed across the full inbox so tabs
        // keep showing real totals while filters are active.
        $allInbox = (clone $baseQuery)->get();

        $readIds = \App\Models\DocumentUserRead::where('user_id', $user->id)
            ->pluck('document_id')
            ->all();

        $unreadNew = $allInbox
            ->where('status', 'SUBMITTED')
            ->whereNotIn('id', $readIds);

        // Badge semantics (one-way dependency):
        // - Category badges are ALWAYS global: Urgent-3, Medium-5, Normal-4
        //   regardless of any department selection.
        // - Department badges answer "which departments have docs for my
        //   selected category?" — scoped by the category filter, 0 elsewhere.
        $scopeForDepartments = fn ($collection) => $categoryFilter
            ? $collection->filter(fn ($doc) => $doc->category?->code === $categoryFilter)
            : $collection;

        $globalCategories = $allInbox
            ->groupBy(fn ($doc) => $doc->category->code)
            ->map->count();

        $globalNewCategories = $unreadNew
            ->groupBy(fn ($doc) => $doc->category->code)
            ->map->count();

        $counts = [
            'categories' => $globalCategories,
            'newCategories' => $globalNewCategories,
            'departments' => $scopeForDepartments($allInbox)
                ->groupBy(fn ($doc) => $doc->department->code)
                ->map->count(),
            'newDepartments' => $scopeForDepartments($unreadNew)
                ->groupBy(fn ($doc) => $doc->department->code)
                ->map->count(),
        ];

        $documents = $baseQuery
            ->when($categoryFilter, function ($q) use ($categoryFilter) {
                $q->whereHas('category', fn ($sq) => $sq->where('code', $categoryFilter));
            })
            ->when($departmentFilter, function ($q) use ($departmentFilter) {
                $q->whereHas('department', fn ($sq) => $sq->where('code', $departmentFilter));
            })
            ->orderByDesc('submitted_at')
            ->get();

        foreach ($documents as $doc) {
            $doc->setAttribute('read_by_me', in_array($doc->id, $readIds));
        }

        // Groups follow the admin-defined category order (Urgent first),
        // newest submissions first inside each group.
        $sorted = $documents->sort(function ($a, $b) {
            $catDiff = ($a->category->sort_order ?? PHP_INT_MAX) <=> ($b->category->sort_order ?? PHP_INT_MAX);
            if ($catDiff !== 0) {
                return $catDiff;
            }

            return ($b->submitted_at?->timestamp ?? 0) <=> ($a->submitted_at?->timestamp ?? 0);
        });

        $grouped = $sorted->groupBy(fn ($doc) => $doc->category->name);

        $categories = Category::where('is_active', true)->orderBy('sort_order')->get();
        // Filter dropdown shows only MY departments — old admin can't even pick others.
        $departments = Department::where('is_active', true)
            ->whereIn('id', $assignedIds)
            ->orderBy('sort_order')->get();

        $viewCounts = [
            'action' => Document::whereIn('status', ['SUBMITTED', 'UNDER_REVIEW'])
                ->whereIn('department_id', $assignedIds)->count(),
            'archive' => Document::where('status', 'REVIEWED')
                ->whereIn('department_id', $assignedIds)->count(),
        ];

        return Inertia::render('Admin/Inbox', [
            // Empty PHP arrays serialize as JSON [] — force {} so Flutter
            // `as Map` casts never throw List<dynamic> errors on empty inboxes.
            'groupedDocuments' => $grouped->isEmpty() ? (object) [] : $grouped,
            'categories' => $categories,
            'departments' => $departments,
            'counts' => $counts,
            'viewCounts' => $viewCounts,
            'filters' => [
                'view' => $view,
                'category' => $categoryFilter,
                'department' => $departmentFilter,
            ],
        ]);
    }

    /**
     * Paginated variant of inbox() for the Flutter client.
     *
     * Search matches exactly the fields the client used to search locally:
     * title, document number and department name. Ordering matches the
     * legacy client-visible order: category sort order first (the legacy
     * grouping), newest submissions first inside each group.
     *
     * Counts keep the legacy badge semantics, computed in SQL over the
     * current view + search term: category badges are global, department
     * badges are scoped by the category filter only, and no count is ever
     * narrowed by the page or the department filter.
     */
    private function inboxPaginated(Request $request): \Illuminate\Http\JsonResponse
    {
        $data = $request->validate([
            'search' => ['nullable', 'string', 'max:100'],
            'page' => ['nullable', 'integer', 'min:1'],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
            'view' => ['nullable', 'in:action,archive'],
            'category' => ['nullable', 'string', 'max:50'],
            'department' => ['nullable', 'string', 'max:50'],
        ]);

        $user = $request->user();
        $view = ($data['view'] ?? 'action') === 'archive' ? 'archive' : 'action';
        $statuses = $view === 'archive' ? ['REVIEWED'] : ['SUBMITTED', 'UNDER_REVIEW'];
        $search = trim((string) ($data['search'] ?? ''));
        $categoryFilter = $data['category'] ?? null;
        $departmentFilter = $data['department'] ?? null;
        $page = (int) ($data['page'] ?? 1);
        $perPage = (int) ($data['per_page'] ?? 25);
        $assignedIds = $user->assignedDepartments()->pluck('departments.id')->all();

        $applySearch = function ($q) use ($search) {
            if ($search === '') {
                return;
            }
            $escaped = addcslashes($search, '%_\\');
            $q->where(function ($w) use ($escaped) {
                $w->where('documents.title', 'like', "%{$escaped}%")
                    ->orWhere('documents.document_number', 'like', "%{$escaped}%")
                    ->orWhereHas('department', fn ($d) => $d->where('name', 'like', "%{$escaped}%"));
            });
        };

        $readIds = \App\Models\DocumentUserRead::where('user_id', $user->id)
            ->pluck('document_id')
            ->all();

        // Base scope for every count: this view's statuses, my departments,
        // the search term. Category/department filters and paging never
        // narrow the badges (department badges additionally honour the
        // category filter, exactly like the legacy in-memory counts).
        $countBase = function () use ($statuses, $assignedIds, $applySearch) {
            $q = Document::query()
                ->whereIn('documents.status', $statuses)
                ->whereIn('documents.department_id', $assignedIds);
            $applySearch($q);

            return $q;
        };
        $groupCounts = fn ($q, string $relation, string $table) => $q
            ->join($table, "{$table}.id", '=', "documents.{$relation}_id")
            ->groupBy("{$table}.code")
            ->selectRaw("{$table}.code as code, COUNT(*) as total")
            ->get()
            ->pluck('total', 'code');
        $asObject = fn ($counts) => $counts->isEmpty() ? (object) [] : $counts;

        $catCounts = $groupCounts($countBase(), 'category', 'categories');
        $newCatCounts = $groupCounts(
            $countBase()->where('documents.status', 'SUBMITTED')->whereNotIn('documents.id', $readIds),
            'category',
            'categories'
        );

        $deptBase = function () use ($countBase, $categoryFilter) {
            $q = $countBase();
            if ($categoryFilter) {
                $q->whereHas('category', fn ($c) => $c->where('code', $categoryFilter));
            }

            return $q;
        };
        $deptCounts = $groupCounts($deptBase(), 'department', 'departments');
        $newDeptCounts = $groupCounts(
            $deptBase()->where('documents.status', 'SUBMITTED')->whereNotIn('documents.id', $readIds),
            'department',
            'departments'
        );

        $viewCounts = [
            'action' => Document::query()
                ->whereIn('documents.status', ['SUBMITTED', 'UNDER_REVIEW'])
                ->whereIn('documents.department_id', $assignedIds)
                ->tap($applySearch)->count(),
            'archive' => Document::query()
                ->where('documents.status', 'REVIEWED')
                ->whereIn('documents.department_id', $assignedIds)
                ->tap($applySearch)->count(),
        ];

        $pageQuery = Document::with(['category', 'department', 'uploader', 'currentVersion'])
            ->whereIn('documents.status', $statuses)
            ->whereIn('documents.department_id', $assignedIds);
        $applySearch($pageQuery);
        if ($categoryFilter) {
            $pageQuery->whereHas('category', fn ($c) => $c->where('code', $categoryFilter));
        }
        if ($departmentFilter) {
            $pageQuery->whereHas('department', fn ($d) => $d->where('code', $departmentFilter));
        }

        $total = (clone $pageQuery)->count();

        $documents = $pageQuery
            ->leftJoin('categories', 'categories.id', '=', 'documents.category_id')
            ->orderBy('categories.sort_order')
            ->orderByDesc('documents.submitted_at')
            ->orderByDesc('documents.id')
            ->select('documents.*')
            ->forPage($page, $perPage)
            ->get();

        foreach ($documents as $doc) {
            $doc->setAttribute('read_by_me', in_array($doc->id, $readIds));
        }

        return response()->json([
            'data' => $documents,
            'total' => $total,
            'page' => $page,
            'per_page' => $perPage,
            'last_page' => max(1, (int) ceil($total / $perPage)),
            'counts' => [
                'categories' => $asObject($catCounts),
                'newCategories' => $asObject($newCatCounts),
                'departments' => $asObject($deptCounts),
                'newDepartments' => $asObject($newDeptCounts),
            ],
            'viewCounts' => $viewCounts,
            'categories' => Category::where('is_active', true)->orderBy('sort_order')->get(),
            'departments' => Department::where('is_active', true)
                ->whereIn('id', $assignedIds)
                ->orderBy('sort_order')->get(),
            // Same value the Inertia share provides on the legacy path.
            'unreadNotificationsCount' => $user->notifications()->where('is_read', false)->count(),
            'filters' => [
                'view' => $view,
                'category' => $categoryFilter,
                'department' => $departmentFilter,
                'search' => $search,
            ],
        ]);
    }

    public function review(Document $document)
    {
        $this->authorize('openReview', $document);

        $document->load(['category', 'department', 'uploader', 'currentVersion']);

        if ($document->status === 'SUBMITTED') {
            $document->update(['status' => 'UNDER_REVIEW']);
        }

        \App\Models\DocumentUserRead::updateOrCreate(
            ['document_id' => $document->id, 'user_id' => auth()->id()],
            ['read_at' => now()]
        );

        auth()->user()?->notifications()
            ->where('document_id', $document->id)
            ->where('is_read', false)
            ->update([
                'is_read' => true,
                'read_at' => now(),
            ]);

        return Inertia::render('Admin/Review', [
            'document' => $document,
            'readOnly' => $document->status === 'REVIEWED',
        ]);
    }

    /**
     * Admin sends a doc to department(s): FYI broadcast, one copy per dept.
     * Broadcasts land as REVIEWED (read-only) so they never clog the inbox.
     */
    public function broadcast(Request $request)
    {
        $user = $request->user();
        $assignedIds = $user->assignedDepartments()->pluck('departments.id')->all();

        $data = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'category_id' => ['required', 'integer', 'exists:categories,id'],
            'department_ids' => ['required', 'array', 'min:1'],
            'department_ids.*' => ['integer', 'exists:departments,id'],
            'pdf_file' => ['required', 'file', 'mimes:pdf', 'max:51200'],
        ]);

        // Can only broadcast to departments I manage.
        $targets = array_values(array_intersect($data['department_ids'], $assignedIds));
        if (empty($targets)) {
            return back()->withErrors(['department_ids' => 'Choose at least one of your departments.']);
        }

        $file = $request->file('pdf_file');
        if (!\App\Services\PdfProcessingService::validatePdf($file->getRealPath())) {
            return back()->withErrors(['pdf_file' => 'Invalid PDF file.']);
        }
        $hash = hash_file('sha256', $file->getRealPath());

        $created = 0;
        foreach ($targets as $deptId) {
            $document = \App\Models\Document::create([
                'title' => $data['title'],
                'department_id' => $deptId,
                'category_id' => $data['category_id'],
                'uploader_id' => $user->id,
                'status' => 'REVIEWED',
                'is_broadcast' => true,
                'submitted_at' => now(),
            ]);
            $version = \App\Models\DocumentVersion::create([
                'document_id' => $document->id,
                'version_number' => 1,
                // One stored blob per copy: copy so per-doc forceDelete never orphans siblings.
                'original_filename' => $file->getClientOriginalName(),
                'storage_path' => \App\Services\FileStorageService::storeQuarantine($file),
                'mime_type' => 'application/pdf',
                'file_size' => $file->getSize(),
                'sha256_hash' => $hash,
                'security_status' => 'QUARANTINED',
                'uploaded_by' => $user->id,
                'uploaded_at' => now(),
                'submitted_at' => now(),
            ]);
            $document->update(['current_version_id' => $version->id]);
            \App\Jobs\ScanUploadedDocument::dispatch($version->id);

            // Notify uploaders in the target department.
            $uploaders = \App\Models\User::where('role', 'uploader')->where('is_active', true)
                ->where('department_id', $deptId)->get();
            foreach ($uploaders as $uploader) {
                \App\Models\Notification::create([
                    'user_id' => $uploader->id,
                    'document_id' => $document->id,
                    'document_version_id' => $version->id,
                    'type' => 'DOCUMENT_REVIEWED',
                    'title' => 'New document from admin',
                    'message' => "{$document->title} was shared with your department.",
                ]);
            }
            \App\Services\AuditLogService::log('DOCUMENT_BROADCAST', $user->id, $document->id, $version->id, [
                'title' => $document->title, 'department_id' => $deptId,
            ]);
            $created++;
        }

        return redirect()->route('admin.inbox')->with('message', "Shared with {$created} department(s).");
    }

    /** List admins with their assigned departments (for reassignment UI). */
    public function assignments()
    {
        // Single page now: users + assignments live together.
        return redirect()->route('admin.users.index');
    }

    /**
     * Replace one admin's department set. Exclusivity rule: a department
     * belongs to at most one admin — held departments 422 with the holder
     * named, so the client can offer an explicit hand-over instead.
     */
    public function syncAssignments(Request $request, \App\Models\User $admin)
    {
        abort_unless($admin->isAdmin(), 422, 'Not an admin user.');
        $data = $request->validate([
            // `present` (not `required`): empty set is valid — full
            // unassignment is how hand-overs start.
            'department_ids' => ['present', 'array'],
            'department_ids.*' => ['integer', 'exists:departments,id'],
        ]);

        $held = \App\Models\Department::whereIn('id', $data['department_ids'])
            ->whereHas('admins', fn ($q) => $q->where('users.id', '!=', $admin->id))
            ->with(['admins:id,name'])
            ->get()
            ->map(fn ($d) => "{$d->name} (held by {$d->admins->firstWhere('id', '!=', $admin->id)?->name})");

        if ($held->isNotEmpty()) {
            return $this->backOrJson(
                $request,
                'Already assigned: '.$held->join(', ').'. Unassign them first or hand them over.',
                'department_ids',
                422
            );
        }

        $admin->assignedDepartments()->sync($data['department_ids']);

        \App\Services\AuditLogService::log('ADMIN_ASSIGNMENTS_SYNCED', $request->user()?->id, null, null, [
            'admin_id' => $admin->id, 'department_ids' => $data['department_ids'],
        ]);

        return $this->backOrJson($request, "Departments updated for {$admin->name}.");
    }
}
