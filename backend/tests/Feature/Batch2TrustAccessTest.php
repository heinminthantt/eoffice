<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Document;
use App\Models\DocumentReview;
use App\Models\DocumentVersion;
use App\Models\Notification;
use App\Models\User;
use App\Services\VerificationCodeService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

/**
 * Batch 2 regressions: notifications/read-all route ordering (B-1),
 * document access scoping (S-3/L-6), sibling policy alignment (S-7),
 * and the verification-code attempt burn limit (S-4/L-11).
 */
class Batch2TrustAccessTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;
    private User $owner;
    private User $colleague;
    private User $otherDept;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed();
        $this->admin = User::where('email', 'admin@sdr.local')->firstOrFail();
        $this->owner = User::where('email', 'fin@sdr.local')->firstOrFail();
        $this->otherDept = User::where('email', 'hr@sdr.local')->firstOrFail();
        $this->colleague = User::forceCreate([
            'name' => 'Finance Colleague',
            'email' => 'fin2@sdr.local',
            'password' => Hash::make('x'),
            'role' => 'uploader',
            'department_id' => $this->owner->department_id,
            'is_active' => true,
        ]);
    }

    private function makeDocument(string $status, bool $broadcast = false): Document
    {
        return Document::forceCreate([
            'title' => "Doc {$status}".($broadcast ? ' broadcast' : ''),
            'department_id' => $this->owner->department_id,
            'category_id' => Category::firstOrFail()->id,
            'uploader_id' => $this->owner->id,
            'status' => $status,
            'is_broadcast' => $broadcast,
        ]);
    }

    public function test_same_department_colleague_cannot_view_another_users_draft(): void
    {
        $draft = $this->makeDocument('DRAFT');

        $this->assertTrue($this->owner->can('view', $draft));
        $this->assertFalse($this->colleague->can('view', $draft));
        $this->assertFalse($this->colleague->can('download', $draft));
        $this->assertFalse($this->colleague->can('viewHistory', $draft));
    }

    public function test_same_department_colleague_can_view_submitted_and_broadcast(): void
    {
        $submitted = $this->makeDocument('SUBMITTED');
        $this->assertTrue($this->colleague->can('view', $submitted));
        $this->assertTrue($this->colleague->can('download', $submitted));
        $this->assertTrue($this->colleague->can('viewHistory', $submitted));

        // Broadcasts reach department members via the index regardless of
        // the submitted-flow statuses.
        $broadcast = $this->makeDocument('DRAFT', broadcast: true);
        $this->assertTrue($this->colleague->can('view', $broadcast));
    }

    public function test_other_department_user_still_blocked(): void
    {
        $submitted = $this->makeDocument('SUBMITTED');
        $this->assertFalse($this->otherDept->can('view', $submitted));
        $this->assertFalse($this->otherDept->can('download', $submitted));
    }

    public function test_version_and_review_policies_match_document_policy(): void
    {
        $draft = $this->makeDocument('DRAFT');
        $version = DocumentVersion::forceCreate([
            'document_id' => $draft->id,
            'version_number' => 1,
            'original_filename' => 'draft.pdf',
            'storage_path' => 'documents/draft.pdf',
            'mime_type' => 'application/pdf',
            'file_size' => 123,
            'sha256_hash' => str_repeat('a', 64),
            'security_status' => 'AVAILABLE',
            'uploaded_by' => $this->owner->id,
        ]);
        $review = DocumentReview::forceCreate([
            'document_id' => $draft->id,
            'document_version_id' => $version->id,
            'reviewer_id' => $this->admin->id,
        ]);

        // Draft: colleague blocked on version + review too, owner allowed.
        $this->assertFalse($this->colleague->can('view', $version));
        $this->assertFalse($this->colleague->can('view', $review));
        $this->assertTrue($this->owner->can('view', $version));

        // An admin with NO assignment to this department gets nothing —
        // previously both sibling policies returned true for any admin.
        $unassignedAdmin = User::forceCreate([
            'name' => 'Unassigned Admin',
            'email' => 'admin-unassigned@sdr.local',
            'password' => Hash::make('x'),
            'role' => 'admin',
            'is_active' => true,
        ]);
        $this->assertFalse($unassignedAdmin->can('view', $version));
        $this->assertFalse($unassignedAdmin->can('view', $review));

        // The assigned admin keeps access.
        $this->assertTrue($this->admin->can('view', $version));
        $this->assertTrue($this->admin->can('view', $review));
    }

    public function test_notifications_read_all_route_is_reachable(): void
    {
        $one = Notification::forceCreate([
            'user_id' => $this->owner->id,
            'type' => 'test',
            'title' => 'One',
            'message' => 'First',
            'is_read' => false,
        ]);
        Notification::forceCreate([
            'user_id' => $this->owner->id,
            'type' => 'test',
            'title' => 'Two',
            'message' => 'Second',
            'is_read' => false,
        ]);

        // Before the route-order fix this 404'd: 'read-all' bound as a
        // notification public_id on the parameterised route above it.
        $this->actingAs($this->owner)
            ->post(route('notifications.read-all'))
            ->assertRedirect();
        $this->assertEquals(
            0,
            Notification::where('user_id', $this->owner->id)->where('is_read', false)->count()
        );

        // The parameterised single-read route still works after the swap.
        $one->update(['is_read' => false, 'read_at' => null]);
        $this->actingAs($this->owner)
            ->post(route('notifications.read', $one->public_id))
            ->assertRedirect();
        $this->assertTrue($one->fresh()->is_read);
    }

    public function test_verification_code_burns_after_max_attempts(): void
    {
        $code = VerificationCodeService::issue('password_reset', 'user:'.$this->owner->id);
        $wrong = $code === '111111' ? '222222' : '111111';
        $max = (int) config('sms.code_max_attempts', 5);

        for ($i = 0; $i < $max; $i++) {
            $this->assertNull(
                VerificationCodeService::check('password_reset', 'user:'.$this->owner->id, $wrong)
            );
        }

        // The counter stopped exactly at the limit after the wrong guesses.
        $attempts = DB::table('verification_codes')
            ->where('purpose', 'password_reset')
            ->where('identifier', 'user:'.$this->owner->id)
            ->value('attempts');
        $this->assertEquals($max, (int) $attempts);

        // Burned: even the correct code is refused now.
        $this->assertNull(
            VerificationCodeService::check('password_reset', 'user:'.$this->owner->id, $code)
        );
    }

    public function test_verification_code_accepts_correct_code_within_limit(): void
    {
        $code = VerificationCodeService::issue('2fa_login', 'user:'.$this->owner->id);
        $row = VerificationCodeService::check('2fa_login', 'user:'.$this->owner->id, $code);
        $this->assertNotNull($row);
    }
}
