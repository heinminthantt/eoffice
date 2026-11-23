<?php

namespace Tests\Feature;

use App\Jobs\ProcessReviewedPdf;
use App\Models\AuditLog;
use App\Models\Category;
use App\Models\Department;
use App\Models\Document;
use App\Models\DocumentReview;
use App\Models\DocumentVersion;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/**
 * Batch 4 — review & data integrity regressions:
 *  L-1/B-3 failed flatten must not be stored/served as the reviewed PDF
 *  L-2/B-4 one review per reviewer per version; latest review is served
 *  L-3     broadcast is all-or-nothing across departments
 *  L-4     document numbers are race-safe and never reissued
 */
class ReviewIntegrityTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;

    private User $financeUser;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed();

        $this->admin = User::where('email', 'admin@sdr.local')->firstOrFail();
        $this->financeUser = User::where('email', 'fin@sdr.local')->firstOrFail();
    }

    private function validPdf(): UploadedFile
    {
        return UploadedFile::fake()->createWithContent(
            'report.pdf',
            \App\Support\SamplePdf::build('Integrity Report', 2)
        );
    }

    private function annotation(string $color): array
    {
        return [[
            'page_number' => 1,
            'x' => 10.5,
            'y' => 20.25,
            'width' => null,
            'height' => null,
            'stroke_points' => [
                ['x' => 50, 'y' => 100],
                ['x' => 120, 'y' => 140],
            ],
            'pressure' => [0.4, 0.8],
            'color' => $color,
            'thickness' => 2,
            'annotation_type' => 'pen',
        ]];
    }

    /** Upload + submit a document as the finance user; returns it fresh. */
    private function submittedDocument(string $title): Document
    {
        Storage::fake('local');
        $category = Category::where('code', 'URGENT')->firstOrFail();

        $this->actingAs($this->financeUser)->post(route('documents.store'), [
            'title' => $title,
            'category_id' => $category->id,
            'department_id' => $this->financeUser->department_id,
            'pdf_file' => $this->validPdf(),
        ]);

        $document = Document::where('title', $title)->firstOrFail();

        $this->actingAs($this->financeUser)
            ->post(route('documents.submit', $document->public_id))
            ->assertRedirect();

        return $document->fresh();
    }

    public function test_same_reviewer_reviewing_twice_keeps_one_review_and_serves_the_latest(): void
    {
        $document = $this->submittedDocument('Twice Reviewed');

        $this->actingAs($this->admin)
            ->post(route('admin.reviews.store', $document->public_id), [
                'annotations' => $this->annotation('#ff0000'),
            ])
            ->assertRedirect(route('admin.inbox'));

        $versionId = $document->fresh()->current_version_id;
        $this->assertEquals(1, DocumentReview::where('document_version_id', $versionId)->count());

        // The policy only allows saving while SUBMITTED/UNDER_REVIEW; the
        // duplicate-row bug bit through the retry/concurrent window in
        // exactly those states, so re-enter UNDER_REVIEW and save again.
        $document->update(['status' => 'UNDER_REVIEW']);

        $this->actingAs($this->admin)
            ->post(route('admin.reviews.store', $document->public_id), [
                'annotations' => $this->annotation('#00ff00'),
            ])
            ->assertRedirect(route('admin.inbox'));

        $reviews = DocumentReview::where('document_version_id', $versionId)->get();
        $this->assertCount(1, $reviews, 'Re-saving must replace, not stack, the reviewer\'s review');

        $review = $reviews->first();
        $this->assertEquals(1, $review->annotation_count);
        $this->assertEquals('#00ff00', $review->annotations->first()->color);
        $this->assertEquals('GENERATED', $review->reviewed_pdf_status);
        $this->assertNotNull($review->reviewed_pdf_path);

        // The served artifact is the second (latest) review's.
        $response = $this->actingAs($this->financeUser)
            ->get(route('files.view-reviewed', $document->public_id));
        $response->assertOk();
        $this->assertStringStartsWith('%PDF-', substr($response->streamedContent(), 0, 5));
    }

    public function test_failed_flatten_records_failed_status_and_serves_no_artifact(): void
    {
        Storage::fake('local');
        Storage::disk('local')->put('broken/original.pdf', 'this is not a pdf at all');

        $document = Document::factory()->create([
            'uploader_id' => $this->financeUser->id,
            'department_id' => $this->financeUser->department_id,
            'status' => 'REVIEWED',
        ]);
        $version = DocumentVersion::create([
            'document_id' => $document->id,
            'version_number' => 1,
            'original_filename' => 'broken.pdf',
            'storage_path' => 'broken/original.pdf',
            'mime_type' => 'application/pdf',
            'file_size' => 24,
            'sha256_hash' => hash('sha256', 'this is not a pdf at all'),
            'security_status' => 'AVAILABLE',
            'uploaded_by' => $this->financeUser->id,
            'uploaded_at' => now(),
        ]);
        $document->update(['current_version_id' => $version->id]);

        $review = DocumentReview::create([
            'document_id' => $document->id,
            'document_version_id' => $version->id,
            'reviewer_id' => $this->admin->id,
            'reviewed_pdf_path' => 'reviews/stale.pdf',
            'reviewed_pdf_hash' => str_repeat('a', 64),
            'annotation_count' => 0,
            'started_at' => now(),
            'saved_at' => now(),
        ]);

        (new ProcessReviewedPdf($review->id))->handle();

        $review->refresh();
        $this->assertEquals('FAILED', $review->reviewed_pdf_status);
        $this->assertNull($review->reviewed_pdf_path, 'Failed generation must not leave an artifact path');
        $this->assertNull($review->reviewed_pdf_hash);
        $this->assertTrue(
            AuditLog::where('action', 'REVIEW_PDF_GENERATION_FAILED')
                ->where('document_id', $document->id)->exists(),
            'Failure must be audit-logged distinctly from success'
        );
        $this->assertFalse(
            AuditLog::where('action', 'REVIEW_PDF_GENERATED')
                ->where('document_id', $document->id)->exists()
        );

        $this->actingAs($this->financeUser)
            ->get(route('files.view-reviewed', $document->public_id))
            ->assertNotFound();
    }

    public function test_broadcast_rolls_back_everything_when_a_later_department_fails(): void
    {
        Storage::fake('local');
        $departments = Department::orderBy('id')->take(2)->get();
        $this->assertCount(2, $departments);
        $this->admin->assignedDepartments()->sync($departments->pluck('id')->all());
        $category = Category::where('code', 'URGENT')->firstOrFail();

        // Fail the SECOND document creation, mid-loop.
        $created = 0;
        Document::created(function () use (&$created) {
            if (++$created === 2) {
                throw new \RuntimeException('simulated mid-broadcast failure');
            }
        });

        $response = $this->actingAs($this->admin)->post(route('admin.documents.broadcast'), [
            'title' => 'Atomic Broadcast',
            'category_id' => $category->id,
            'department_ids' => $departments->pluck('id')->all(),
            'pdf_file' => $this->validPdf(),
        ]);

        $response->assertServerError();
        $this->assertEquals(0, Document::where('title', 'Atomic Broadcast')->count(),
            'A failed broadcast must not leave the first department\'s copy behind');
        $this->assertEquals(0, Notification::where('type', 'DOCUMENT_REVIEWED')
            ->whereIn('document_id', Document::withTrashed()->where('title', 'Atomic Broadcast')->pluck('id'))
            ->count());
    }

    public function test_broadcast_to_two_departments_creates_both_with_unique_numbers(): void
    {
        Storage::fake('local');
        $departments = Department::orderBy('id')->take(2)->get();
        $this->admin->assignedDepartments()->sync($departments->pluck('id')->all());
        $category = Category::where('code', 'URGENT')->firstOrFail();

        $this->actingAs($this->admin)->post(route('admin.documents.broadcast'), [
            'title' => 'Clean Broadcast',
            'category_id' => $category->id,
            'department_ids' => $departments->pluck('id')->all(),
            'pdf_file' => $this->validPdf(),
        ])->assertRedirect(route('admin.inbox'));

        $docs = Document::where('title', 'Clean Broadcast')->get();
        $this->assertCount(2, $docs);
        $this->assertEquals(2, $docs->pluck('document_number')->unique()->count());
    }

    public function test_document_numbers_are_sequential_and_never_reissued_after_force_delete(): void
    {
        $docs = collect(range(1, 3))->map(fn () => Document::factory()->create([
            'uploader_id' => $this->financeUser->id,
            'department_id' => $this->financeUser->department_id,
        ]));

        $numbers = $docs->pluck('document_number');
        $numbers->each(fn ($n) => $this->assertMatchesRegularExpression('/^DOC-\d{4}-\d{6}$/', $n));
        $this->assertEquals(3, $numbers->unique()->count());

        $suffixes = $numbers->map(fn ($n) => (int) substr($n, -6))->sort()->values();
        $this->assertEquals($suffixes[0] + 1, $suffixes[1]);
        $this->assertEquals($suffixes[1] + 1, $suffixes[2]);

        // Force-deleting the highest number must not free it for reuse.
        $victim = $docs->firstWhere('document_number', $numbers->max());
        $victimNumber = $victim->document_number;
        $victim->forceDelete();

        $next = Document::factory()->create([
            'uploader_id' => $this->financeUser->id,
            'department_id' => $this->financeUser->department_id,
        ]);

        $this->assertNotEquals($victimNumber, $next->document_number);
        $this->assertEquals($suffixes[2] + 1, (int) substr($next->document_number, -6));
    }
}
