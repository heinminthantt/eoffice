<?php

namespace App\Http\Controllers;

use App\Events\DocumentSubmitted;
use App\Http\Requests\StoreDocumentRequest;
use App\Http\Requests\UpdateDocumentRequest;
use App\Http\Requests\SubmitDocumentRequest;
use App\Models\Category;
use App\Models\Department;
use App\Models\Document;
use App\Models\DocumentVersion;
use App\Services\AuditLogService;
use App\Services\FileStorageService;
use App\Services\PdfProcessingService;
use App\Jobs\ScanUploadedDocument;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Inertia\Inertia;

class DocumentController extends Controller
{
    public function index(Request $request)
    {
        $user = Auth::user();
        $filters = $request->validate([
            'search' => ['nullable', 'string', 'max:100'],
            'status' => ['nullable', 'in:DRAFT,SUBMITTED,UNDER_REVIEW,REVIEWED,TRASH'],
            'category_id' => ['nullable', 'integer'],
            'department_id' => ['nullable', 'integer'],
        ]);
        $isTrash = ($filters['status'] ?? null) === 'TRASH';

        $query = Document::with(['category', 'department', 'uploader', 'currentVersion']);

        if ($isTrash) {
            $query->onlyTrashed();
        } elseif ($user->isUploader()) {
            // Own uploads + admin broadcasts to my department (FYI, read-only).
            $query->where(function ($w) use ($user) {
                $w->where('uploader_id', $user->id)
                  ->orWhere(function ($b) use ($user) {
                      $b->where('is_broadcast', true)
                        ->where('department_id', $user->department_id);
                  });
            });
        } else {
            // Admins never see drafts — those belong to the uploader alone
            $query->whereIn('status', ['SUBMITTED', 'UNDER_REVIEW', 'REVIEWED']);
            // …and only their assigned departments (see AdminDocumentController).
            $assignedIds = $user->assignedDepartments()->pluck('departments.id')->all();
            $query->whereIn('department_id', $assignedIds);
        }

        // Search across title and human-readable document number
        if ($search = trim((string) $request->input('search'))) {
            $escaped = addcslashes($search, '%_\\');
            $query->where(function ($w) use ($escaped) {
                $w->where('title', 'like', "%{$escaped}%")
                  ->orWhere('document_number', 'like', "%{$escaped}%");
            });
        }

        $status = $filters['status'] ?? null;
        if ($status && !$isTrash) {
            $query->where('status', $status);
        }

        if ($categoryId = ($filters['category_id'] ?? null)) {
            $query->where('category_id', $categoryId);
        }

        if ($user->isAdmin() && ($departmentId = ($filters['department_id'] ?? null))) {
            $query->where('department_id', $departmentId);
        }

        $documents = $query->orderBy('created_at', 'desc')
            ->paginate(20)
            ->withQueryString();

        return Inertia::render('Documents/Index', [
            'documents' => $documents,
            'filters' => [
                'search' => (string) $request->input('search', ''),
                'status' => (string) ($isTrash ? 'TRASH' : $request->input('status', '')),
                'category_id' => (string) $request->input('category_id', ''),
                'department_id' => (string) $request->input('department_id', ''),
            ],
            'categories' => Category::where('is_active', true)->orderBy('sort_order')->get(),
            'departments' => Department::where('is_active', true)->orderBy('sort_order')->get(),
        ]);
    }

    /**
     * Lightweight filter metadata (categories + departments) in one JSON
     * response. Replaces the client's old behaviour of fetching the full
     * paginated GET /documents payload (sometimes several times, via
     * several fallback paths) just to fill two dropdown lists.
     */
    public function meta()
    {
        return response()->json([
            'categories' => Category::where('is_active', true)->orderBy('sort_order')->get(),
            'departments' => Department::where('is_active', true)->orderBy('sort_order')->get(),
        ]);
    }

    public function trash(Request $request, Document $document)
    {
        $this->authorize('trash', $document);

        // Idempotent: double-clicks or stale UI must never 404
        if (!$document->trashed()) {
            $document->delete();

            AuditLogService::log('DOCUMENT_TRASHED', $request->user()?->id, $document->id, null, [
                'title' => $document->title,
            ]);
        }

        // Never redirect back to the Show page — it 404s for trashed docs.
        return redirect()->route('documents.index', ['status' => 'TRASH'])
            ->with('message', 'Document moved to trash. Restore it any time from the Trash tab.');
    }

    public function restore(Request $request, Document $document)
    {
        $this->authorize('restore', $document);

        if ($document->trashed()) {
            $document->restore();

            AuditLogService::log('DOCUMENT_RESTORED', $request->user()?->id, $document->id);
        }

        return back()->with('message', 'Document restored.');
    }

    public function forceDestroy(Request $request, Document $document)
    {
        $this->authorize('deleteForever', $document);

        // Remove stored artifacts so nothing is orphaned on disk.
        // Eager-load both relations up front instead of lazy-loading
        // them one query at a time inside the delete loops.
        $document->loadMissing(['versions', 'reviews']);
        foreach ($document->versions as $version) {
            Storage::disk('local')->delete($version->storage_path);
        }
        foreach ($document->reviews as $review) {
            if ($review->reviewed_pdf_path) {
                Storage::disk('local')->delete($review->reviewed_pdf_path);
            }
        }

        $title = $document->title;
        $document->forceDelete();

        AuditLogService::log('DOCUMENT_DELETED_PERMANENTLY', $request->user()?->id, null, null, [
            'title' => $title,
        ]);

        return back()->with('message', 'Document permanently deleted.');
    }

    public function create()
    {
        $this->authorize('create', Document::class);

        return Inertia::render('Documents/Create', [
            'categories' => Category::where('is_active', true)->orderBy('sort_order')->get(),
            'departments' => Department::where('is_active', true)->orderBy('sort_order')->get(),
        ]);
    }

    public function store(StoreDocumentRequest $request)
    {
        $this->authorize('create', Document::class);

        // 3 attempts: concurrent creates may collide on document_number unique key.
        return DB::transaction(function () use ($request) {
            $user = Auth::user();
            $file = $request->file('pdf_file');

            // Validate PDF signature
            $tempPath = $file->getRealPath();
            if (!PdfProcessingService::validatePdf($tempPath)) {
                return back()->withErrors(['pdf_file' => 'Invalid PDF file.']);
            }

            // Store in quarantine first
            $quarantinePath = FileStorageService::storeQuarantine($file);

            $document = Document::create([
                'title' => $request->title,
                // Uploader sends only to their admin: dept is forced, never client-chosen.
                'department_id' => $user->department_id,
                'category_id' => $request->category_id,
                'uploader_id' => $user->id,
                'status' => 'DRAFT',
            ]);
            $version = DocumentVersion::create([
                'document_id' => $document->id,
                'version_number' => 1,
                'original_filename' => $file->getClientOriginalName(),
                'storage_path' => $quarantinePath,
                'mime_type' => 'application/pdf', // PDFs only; never trust client-supplied mime
                'file_size' => $file->getSize(),
                'sha256_hash' => hash_file('sha256', $tempPath),
                'security_status' => 'QUARANTINED',
                'uploaded_by' => $user->id,
                'uploaded_at' => now(),
            ]);

            $document->update(['current_version_id' => $version->id]);

            AuditLogService::log(
                'DOCUMENT_CREATED',
                $user->id,
                $document->id,
                $version->id,
                ['title' => $document->title]
            );

            // Queue virus scan
            ScanUploadedDocument::dispatch($version->id);

            return redirect()->route('documents.show', $document->public_id)
                ->with('message', 'Document saved as draft.');
        }, 3);
    }

    public function show(Document $document)
    {
        $this->authorize('view', $document);

        $document->load(['category', 'department', 'uploader', 'versions', 'currentVersion']);

        Auth::user()?->notifications()
            ->where('document_id', $document->id)
            ->where('is_read', false)
            ->update([
                'is_read' => true,
                'read_at' => now(),
            ]);

        return Inertia::render('Documents/Show', [
            'document' => $document,
        ]);
    }

    public function edit(Document $document)
    {
        $this->authorize('update', $document);

        $document->load(['category', 'currentVersion']);

        return Inertia::render('Documents/Edit', [
            'document' => $document,
            'categories' => Category::where('is_active', true)->orderBy('sort_order')->get(),
            'departments' => Department::where('is_active', true)->orderBy('sort_order')->get(),
        ]);
    }

    public function update(UpdateDocumentRequest $request, Document $document)
    {
        $this->authorize('update', $document);

        return DB::transaction(function () use ($request, $document) {
            // Validate the replacement PDF BEFORE writing anything:
            // returning withErrors() from inside the transaction commits,
            // so validating after the title/category writes used to save
            // the metadata changes even when the PDF was rejected.
            $file = $request->hasFile('pdf_file') ? $request->file('pdf_file') : null;
            $tempPath = null;

            if ($file) {
                $tempPath = $file->getRealPath();

                if (!PdfProcessingService::validatePdf($tempPath)) {
                    return back()->withErrors(['pdf_file' => 'Invalid PDF file.']);
                }
            }

            if ($request->has('title')) {
                $document->update(['title' => $request->title]);
            }

            if ($request->has('category_id')) {
                $document->update(['category_id' => $request->category_id]);
            }

            // department_id is intentionally ignored: docs stay in the uploader's
            // own department so they always route to their admin.

            if ($file) {
                $quarantinePath = FileStorageService::storeQuarantine($file);

                $version = DocumentVersion::create([
                    'document_id' => $document->id,
                    'version_number' => $document->versions()->max('version_number') + 1,
                    'original_filename' => $file->getClientOriginalName(),
                    'storage_path' => $quarantinePath,
                    'mime_type' => 'application/pdf', // PDFs only; never trust client-supplied mime
                    'file_size' => $file->getSize(),
                    'sha256_hash' => hash_file('sha256', $tempPath),
                    'security_status' => 'QUARANTINED',
                    'uploaded_by' => Auth::id(),
                    'uploaded_at' => now(),
                ]);

                $document->update(['current_version_id' => $version->id]);
                ScanUploadedDocument::dispatch($version->id);
            }

            AuditLogService::log('DOCUMENT_UPDATED', Auth::id(), $document->id);

            return redirect()->route('documents.show', $document->public_id)
                ->with('message', 'Document updated.');
        });
    }

    public function submit(SubmitDocumentRequest $request, Document $document)
    {
        $this->authorize('submit', $document);

        $version = $document->currentVersion;

        if (!$version || $version->security_status !== 'AVAILABLE') {
            return back()->withErrors(['document' => 'Document is not ready for submission.']);
        }

        // No admin assigned to this department (yet) → submitting would black-hole it.
        $hasAdmin = \App\Models\User::where('role', 'admin')->where('is_active', true)
            ->whereHas('assignedDepartments', fn ($q) => $q->where('departments.id', $document->department_id))
            ->exists();
        if (!$hasAdmin) {
            return back()->withErrors(['document' => 'No admin is assigned to your department yet. Please contact support.']);
        }

        $document->update([
            'status' => 'SUBMITTED',
            'submitted_at' => now(),
        ]);

        $version->update(['submitted_at' => now()]);

        DocumentSubmitted::dispatch($document);

        return redirect()->route('documents.show', $document->public_id)
            ->with('message', 'Document submitted for review.');
    }

    public function createVersion(Request $request, Document $document)
    {
        $this->authorize('createVersion', $document);

        $request->validate([
            'pdf_file' => ['required', 'file', 'mimes:pdf', 'max:51200'],
        ]);

        return DB::transaction(function () use ($request, $document) {
            $file = $request->file('pdf_file');
            $tempPath = $file->getRealPath();

            if (!PdfProcessingService::validatePdf($tempPath)) {
                return back()->withErrors(['pdf_file' => 'Invalid PDF file.']);
            }

            $quarantinePath = FileStorageService::storeQuarantine($file);

            $version = DocumentVersion::create([
                'document_id' => $document->id,
                'version_number' => $document->versions()->max('version_number') + 1,
                'original_filename' => $file->getClientOriginalName(),
                'storage_path' => $quarantinePath,
                'mime_type' => 'application/pdf', // PDFs only; never trust client-supplied mime
                'file_size' => $file->getSize(),
                'sha256_hash' => hash_file('sha256', $tempPath),
                'security_status' => 'QUARANTINED',
                'uploaded_by' => Auth::id(),
                'uploaded_at' => now(),
            ]);

            $document->update([
                'status' => 'DRAFT',
                'current_version_id' => $version->id,
                'submitted_at' => null,
            ]);

            ScanUploadedDocument::dispatch($version->id);
            AuditLogService::log('VERSION_CREATED', Auth::id(), $document->id, $version->id);

            return redirect()->route('documents.show', $document->public_id)
                ->with('message', 'New version uploaded.');
        });
    }
}
