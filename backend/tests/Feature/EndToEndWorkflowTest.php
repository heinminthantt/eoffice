<?php

namespace Tests\Feature;

use App\Models\AuditLog;
use App\Models\Category;
use App\Models\Department;
use App\Models\Document;
use App\Models\DocumentReview;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class EndToEndWorkflowTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;

    private User $financeUser;

    private User $hrUser;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed();

        $this->admin = User::where('email', 'admin@sdr.local')->firstOrFail();
        $this->financeUser = User::where('email', 'fin@sdr.local')->firstOrFail();
        $this->hrUser = User::where('email', 'hr@sdr.local')->firstOrFail();
    }

    private function validPdf(): UploadedFile
    {
        return UploadedFile::fake()->createWithContent(
            'budget-report.pdf',
            \App\Support\SamplePdf::build('Budget Report', 2)
        );
    }

    public function test_complete_demo_workflow(): void
    {
        Storage::fake('local');

        // Step 1-5: Finance user creates, saves draft and submits document
        $category = Category::where('code', 'URGENT')->firstOrFail();

        $response = $this->actingAs($this->financeUser)
            ->post(route('documents.store'), [
                'title' => 'E2E Workflow Document',
                'category_id' => $category->id,
                'department_id' => $this->financeUser->department_id,
                'pdf_file' => $this->validPdf(),
            ]);

        $document = Document::where('title', 'E2E Workflow Document')->firstOrFail();
        $response->assertRedirect(route('documents.show', $document->public_id));

        $this->assertEquals('DRAFT', $document->status);
        $version = $document->fresh()->currentVersion;
        $this->assertNotNull($version, 'Current version should be set after upload');
        $this->assertNotEquals('budget-report.pdf', basename($version->storage_path), 'Storage name must be random');
        $this->assertEquals(64, strlen($version->sha256_hash));
        // Sync queue scans immediately during the request
        $this->assertEquals('AVAILABLE', $version->security_status);
        $this->actingAs($this->financeUser)
            ->post(route('documents.submit', $document->public_id))
            ->assertRedirect();

        $document->refresh();
        $this->assertEquals('SUBMITTED', $document->status);
        $this->assertEquals('AVAILABLE', $document->currentVersion->security_status);

        // Step 6-13: Admin sees it in inbox, reviews with annotations
        $inbox = $this->actingAs($this->admin)->get(route('admin.inbox'));
        $inbox->assertInertia(fn ($page) => $page->component('Admin/Inbox'));

        $reviewPage = $this->get(route('admin.documents.review', $document->public_id));
        $reviewPage->assertOk();

        $annotations = [
            [
                'page_number' => 1,
                'x' => 10.5,
                'y' => 20.25,
                'width' => null,
                'height' => null,
                'stroke_points' => [
                    ['x' => 50, 'y' => 100],
                    ['x' => 120, 'y' => 140],
                    ['x' => 200, 'y' => 90],
                ],
                'pressure' => [0.4, 0.8],
                'color' => '#ff0000',
                'thickness' => 2,
                'annotation_type' => 'pen',
            ],
            [
                'page_number' => 2,
                'x' => 30,
                'y' => 40,
                'width' => null,
                'height' => null,
                'stroke_points' => [
                    ['x' => 30, 'y' => 40],
                    ['x' => 300, 'y' => 45],
                ],
                'pressure' => null,
                'color' => '#fef08a',
                'thickness' => 16,
                'annotation_type' => 'highlighter',
            ],
        ];

        $saveResponse = $this->post(route('admin.reviews.store', $document->public_id), [
            'annotations' => $annotations,
        ]);
        $saveResponse->assertRedirect(route('admin.inbox'));

        $document->refresh();
        $this->assertEquals('REVIEWED', $document->status);

        $review = DocumentReview::where('document_id', $document->id)->firstOrFail();
        $this->assertNotNull($review->saved_at);
        $this->assertEquals(2, $review->annotation_count);
        $this->assertCount(2, $review->annotations);

        // Original remains immutable
        $this->assertEquals($version->sha256_hash, $document->fresh()->currentVersion->sha256_hash);

        // Reviewed artifact is a NEW flattened PDF, not a copy of the original
        $this->assertNotNull($review->reviewed_pdf_path, 'Reviewed PDF artifact must be generated');
        $this->assertNotNull($review->reviewed_pdf_hash);
        $this->assertNotEquals($version->sha256_hash, $review->reviewed_pdf_hash);

        $flattened = Storage::disk('local')->get($review->reviewed_pdf_path);
        $this->assertStringStartsWith('%PDF-', $flattened);
        $this->assertStringContainsString('/XObject', $flattened, 'Original page must be embedded as template');

        // Ink operators live inside FlateDecode content streams
        $decompressed = '';
        preg_match_all('/stream\r?\n(.*?)\r?\nendstream/s', $flattened, $matches);
        foreach ($matches[1] as $raw) {
            $data = @gzuncompress($raw);
            if ($data !== false) {
                $decompressed .= "\n".$data;
            }
        }
        $this->assertStringContainsString(' l', $decompressed, 'Flattened PDF must contain vector line segments');
        $this->assertStringContainsString(' c h f', $decompressed, 'Flattened PDF must contain round-cap circle fills');
        $this->assertStringContainsString('1.000 0.000 0.000 RG', $decompressed, 'Pen stroke color must be applied');

        // Step 16: Uploader receives notification
        $this->assertTrue(
            Notification::where('user_id', $this->financeUser->id)
                ->where('type', 'DOCUMENT_REVIEWED')
                ->exists()
        );

        // Step 19-22: Finance user sees unread notification and opens reviewed PDF
        $notifPage = $this->actingAs($this->financeUser)->get(route('notifications.index'));
        $notifPage->assertInertia(fn ($page) => $page->component('Notifications/Index'));

        $notification = Notification::where('user_id', $this->financeUser->id)->firstOrFail();
        $this->assertFalse((bool) $notification->is_read);

        $reviewedPdf = $this->get(route('files.view-reviewed', $document->public_id));
        $reviewedPdf->assertOk();
        $this->assertStringStartsWith('%PDF-', substr($reviewedPdf->streamedContent(), 0, 5));

        // Step 23-24: Upload revised version and resubmit
        $this->actingAs($this->financeUser)
            ->post(route('documents.version', $document->public_id), [
                'pdf_file' => $this->validPdf(),
            ])
            ->assertRedirect();

        $document->refresh();
        $this->assertEquals(2, $document->versions()->count());
        $this->assertEquals('DRAFT', $document->status);

        $this->post(route('documents.submit', $document->public_id))->assertRedirect();
        $this->assertEquals('SUBMITTED', $document->fresh()->status);

        // Step 29: History contains every version/review
        $show = $this->actingAs($this->financeUser)->get(route('documents.show', $document->public_id));
        $show->assertInertia(fn ($page) => $page
            ->component('Documents/Show')
            ->has('document'));
    }
}
