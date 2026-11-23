<?php

namespace Tests\Feature;

use App\Models\AuditLog;
use App\Models\Category;
use App\Models\Document;
use App\Models\DocumentReview;
use App\Models\DocumentVersion;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\RateLimiter;
use Tests\TestCase;

class SecurityAuthorizationTest extends TestCase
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

    private function createSubmittedFinanceDocument(): Document
    {
        $file = UploadedFile::fake()->createWithContent(
            'finance.pdf',
            "%PDF-1.4\n1 0 obj<</Type/Catalog>>endobj\ntrailer<</Size 2/Root 1 0 R>>\n%%EOF"
        );

        $this->actingAs($this->financeUser)
            ->post(route('documents.store'), [
                'title' => 'Finance Secret Doc',
                'category_id' => Category::first()->id,
                'department_id' => $this->financeUser->department_id,
                'pdf_file' => $file,
            ])
            ->assertRedirect();

        $document = Document::where('title', 'Finance Secret Doc')->firstOrFail();

        $this->post(route('documents.submit', $document->public_id))->assertRedirect();

        return $document->fresh();
    }

    // CRITICAL: Uploader A accesses Department B documents -> DENIED
    public function test_uploader_cannot_view_other_department_document(): void
    {
        $document = $this->createSubmittedFinanceDocument();

        $this->actingAs($this->hrUser)
            ->get(route('documents.show', $document->public_id))
            ->assertForbidden();

        $this->actingAs($this->hrUser)
            ->get(route('files.view-original', [$document->public_id, $document->current_version_id]))
            ->assertForbidden();
    }

    // CRITICAL: Uploader modifies submitted version -> DENIED
    public function test_uploader_cannot_modify_submitted_document(): void
    {
        $document = $this->createSubmittedFinanceDocument();

        $newFile = UploadedFile::fake()->createWithContent(
            'tampered.pdf',
            "%PDF-1.4\n%%EOF"
        );

        $this->actingAs($this->financeUser)
            ->post(route('documents.update', $document->public_id), [
                'title' => 'Tampered Title',
                'pdf_file' => $newFile,
            ])
            ->assertForbidden();

        $document->refresh();
        $this->assertEquals('Finance Secret Doc', $document->title);
        $this->assertEquals(1, $document->versions()->count());
    }

    // CRITICAL: Uploader calls admin review endpoint -> DENIED
    public function test_uploader_cannot_access_admin_endpoints(): void
    {
        $document = $this->createSubmittedFinanceDocument();

        $this->actingAs($this->financeUser)
            ->get(route('admin.inbox'))
            ->assertForbidden();

        $this->actingAs($this->financeUser)
            ->get(route('admin.documents.review', $document->public_id))
            ->assertForbidden();

        $this->actingAs($this->financeUser)
            ->post(route('admin.reviews.store', $document->public_id), [
                'annotations' => [],
            ])
            ->assertForbidden();

        $this->actingAs($this->financeUser)
            ->post(route('admin.categories.store'), ['name' => 'Hack', 'code' => 'HACK'])
            ->assertForbidden();
    }

    // CRITICAL: User downloads unauthorized PDF -> DENIED
    public function test_unauthorized_user_cannot_stream_files(): void
    {
        $document = $this->createSubmittedFinanceDocument();

        // Anonymous user (forget the resolved actingAs guard)
        auth()->guard('web')->forgetUser();

        $this->get(route('files.view-original', [$document->public_id, $document->current_version_id]))
            ->assertRedirect(route('login'));

        // HR department user
        $this->actingAs($this->hrUser)
            ->get(route('files.view-reviewed', $document->public_id))
            ->assertForbidden();
    }

    // CRITICAL: Version of one document cannot be smuggled via another document's URL
    public function test_version_must_belong_to_document(): void
    {
        $docA = $this->createSubmittedFinanceDocument();

        $file = UploadedFile::fake()->createWithContent(
            'hr.pdf',
            "%PDF-1.4\n%%EOF"
        );

        $this->actingAs($this->hrUser)
            ->post(route('documents.store'), [
                'title' => 'HR Doc',
                'category_id' => Category::first()->id,
                'department_id' => $this->hrUser->department_id,
                'pdf_file' => $file,
            ])
            ->assertRedirect();

        $docB = Document::where('title', 'HR Doc')->firstOrFail();

        // HR user owns docB; try to read docA's version through docB's URL
        $this->actingAs($this->hrUser)
            ->get(route('files.view-original', [$docB->public_id, $docA->currentVersion->id]))
            ->assertForbidden();
    }

    // CRITICAL: User modifies another user's notification -> DENIED
    public function test_user_cannot_mark_other_users_notification_read(): void
    {
        $document = $this->createSubmittedFinanceDocument();

        // Admin saves review -> notification created for finance uploader
        $review = DocumentReview::create([
            'document_id' => $document->id,
            'document_version_id' => $document->current_version_id,
            'reviewer_id' => $this->admin->id,
            'started_at' => now(),
            'saved_at' => now(),
            'annotation_count' => 1,
            'reviewed_pdf_path' => 'reviews/test/reviewed.pdf',
            'reviewed_pdf_hash' => str_repeat('a', 64),
        ]);

        \App\Events\DocumentReviewed::dispatch($review);

        $notification = Notification::where('user_id', $this->financeUser->id)->firstOrFail();
        $this->assertFalse((bool) $notification->is_read);

        // HR user attempts to mark finance user's notification as read
        $this->actingAs($this->hrUser)
            ->post(route('notifications.read', $notification->public_id))
            ->assertForbidden();

        $this->assertFalse($notification->fresh()->is_read);

        // Owner can mark it read
        $this->actingAs($this->financeUser)
            ->post(route('notifications.read', $notification->public_id))
            ->assertRedirect();

        $this->assertTrue($notification->fresh()->is_read);
    }

    // Submitter flow: department is chosen by submitter (target review department)
    // Uploader is locked to their own department: a forged department_id is ignored.
    public function test_department_id_from_request_is_ignored(): void
    {
        $hrDepartment = \App\Models\Department::where('code', 'HR')->firstOrFail();

        $file = UploadedFile::fake()->createWithContent(
            'sneaky.pdf',
            "%PDF-1.4\n%%EOF"
        );

        $this->actingAs($this->financeUser)
            ->post(route('documents.store'), [
                'title' => 'Cross Dept Attempt',
                'category_id' => Category::first()->id,
                'department_id' => $hrDepartment->id,
                'pdf_file' => $file,
            ])
            ->assertRedirect();

        $document = Document::where('title', 'Cross Dept Attempt')->firstOrFail();
        // Forged department ignored — doc stays in the uploader's own department.
        $this->assertEquals($this->financeUser->department_id, $document->department_id);
        $this->assertNotEquals($hrDepartment->id, $document->department_id);
        // owner can still view their own document
        $this->actingAs($this->financeUser)->get(route('documents.show', $document->public_id))->assertOk();
        // HR user (forged dept) can NOT view it
        $this->actingAs($this->hrUser)->get(route('documents.show', $document->public_id))->assertForbidden();
    }

    // Guests must be redirected to login on every protected route
    public function test_guests_cannot_access_protected_routes(): void
    {
        foreach ([
            route('dashboard'),
            route('documents.index'),
            route('notifications.index'),
            route('admin.inbox'),
        ] as $url) {
            $this->get($url)->assertRedirect(route('login'));
        }
    }

    // Disabled accounts must not authenticate or retain access
    public function test_inactive_user_cannot_login(): void
    {
        $this->hrUser->forceFill(['is_active' => false])->save();

        RateLimiter::clear('login|'.$this->hrUser->email.'|127.0.0.1');

        $response = $this->post(route('login.post'), [
            'email' => $this->hrUser->email,
            'password' => 'SecureUser2026!',
        ]);

        $response->assertSessionHasErrors();
        $this->assertGuest();
    }

    // Login throttling: 6th attempt must be locked out
    public function test_login_is_rate_limited_after_five_failures(): void
    {
        RateLimiter::clear('login|'.$this->hrUser->email.'|127.0.0.1');

        foreach (range(1, 5) as $i) {
            $this->post(route('login.post'), [
                'email' => $this->hrUser->email,
                'password' => 'wrong-password',
            ])->assertSessionHasErrors();
        }

        $this->post(route('login.post'), [
            'email' => $this->hrUser->email,
            'password' => 'wrong-password',
        ])->assertSessionHasErrors();

        // Even the correct password is refused while locked out
        $this->post(route('login.post'), [
            'email' => $this->hrUser->email,
            'password' => 'SecureUser2026!',
        ])->assertSessionHasErrors();

        $this->assertGuest();
    }

    // Non-PDF payloads must be rejected by validation pipeline
    public function test_non_pdf_upload_rejected(): void
    {
        $exe = UploadedFile::fake()->createWithContent('malware.exe', "MZ\x90\x00fake-binary");

        $this->actingAs($this->financeUser)
            ->post(route('documents.store'), [
                'title' => 'Malicious Upload',
                'category_id' => Category::first()->id,
                'department_id' => $this->financeUser->department_id,
                'pdf_file' => $exe,
            ])
            ->assertSessionHasErrors(['pdf_file']);

        $this->assertNull(Document::where('title', 'Malicious Upload')->first());
    }

    // Fake extension with non-PDF content must be rejected (magic byte check)
    public function test_pdf_extension_with_invalid_content_rejected(): void
    {
        $fake = UploadedFile::fake()->createWithContent(
            'not-really.pdf',
            '<?php echo "pwned"; ?>'
        );

        $this->actingAs($this->financeUser)
            ->post(route('documents.store'), [
                'title' => 'Fake PDF',
                'category_id' => Category::first()->id,
                'department_id' => $this->financeUser->department_id,
                'pdf_file' => $fake,
            ])
            ->assertSessionHasErrors();

        $this->assertNull(Document::where('title', 'Fake PDF')->first());
    }

    // Security events are audit-logged
    public function test_security_events_are_audit_logged(): void
    {
        RateLimiter::clear('login|'.$this->financeUser->email.'|127.0.0.1');

        $document = $this->createSubmittedFinanceDocument();

        $actions = AuditLog::pluck('action')->all();
        $this->assertContains('DOCUMENT_CREATED', $actions);
        $this->assertContains('DOCUMENT_SUBMITTED', $actions);

        // Real login POST records LOGIN_SUCCESS
        $this->post(route('login.post'), [
            'email' => $this->admin->email,
            'password' => 'SecureAdmin2026!',
        ])->assertRedirect();

        $this->assertContains('LOGIN_SUCCESS', AuditLog::pluck('action')->all());

        // Failed login also logged
        RateLimiter::clear('login|'.$this->hrUser->email.'|127.0.0.1');
        $this->post(route('login.post'), [
            'email' => $this->hrUser->email,
            'password' => 'definitely-wrong',
        ]);
        $this->assertContains('LOGIN_FAILED', AuditLog::pluck('action')->all());
    }

    // Storage paths must never leak to the client
    public function test_storage_paths_are_not_exposed_in_responses(): void
    {
        $document = $this->createSubmittedFinanceDocument();

        $show = $this->actingAs($this->financeUser)
            ->get(route('documents.show', $document->public_id))
            ->assertOk()
            ->getContent();

        $this->assertStringNotContainsString('/home/', $show);
        $this->assertStringNotContainsString('storage/app/private', $show);
        $this->assertStringNotContainsString((string) $document->currentVersion->storage_path, $show);
    }

    // Sequential IDs must not be usable as public document identifiers
    public function test_sequential_ids_are_not_valid_public_identifiers(): void
    {
        $document = $this->createSubmittedFinanceDocument();

        $this->actingAs($this->financeUser)
            ->get("/documents/{$document->id}")
            ->assertNotFound();
    }
}
