<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Department;
use App\Models\Document;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class V2VerificationTest extends TestCase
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

    private function validPdf(string $name = 'doc.pdf'): UploadedFile
    {
        return UploadedFile::fake()->createWithContent($name, \App\Support\SamplePdf::build('Doc', 1));
    }

    public function test_v2_upload_goes_to_admin_and_review_like_v1(): void
    {
        Storage::fake('local');
        $category = Category::where('code', 'URGENT')->firstOrFail();

        // ---- V1: create, submit, review ----
        $this->actingAs($this->financeUser)->post(route('documents.store'), [
            'title' => 'V1 Doc',
            'category_id' => $category->id,
            'department_id' => $this->financeUser->department_id,
            'pdf_file' => $this->validPdf('v1.pdf'),
        ])->assertRedirect();
        $doc = Document::where('title','V1 Doc')->firstOrFail();
        $this->assertEquals('DRAFT', $doc->status);
        $this->assertEquals('AVAILABLE', $doc->fresh()->currentVersion->security_status);
        // submit
        $this->actingAs($this->financeUser)->post(route('documents.submit', $doc->public_id))->assertRedirect();
        $doc->refresh();
        $this->assertEquals('SUBMITTED', $doc->status);
        // admin sees in inbox
        $inbox = $this->actingAs($this->admin)->get(route('admin.inbox'));
        $inbox->assertInertia(fn($p)=>$p->component('Admin/Inbox'));
        $inboxGrouped = $inbox->viewData('page')['props']['groupedDocuments'] ?? null;
        // Check via db that inbox query would find doc
        $this->assertTrue(Document::where('id',$doc->id)->whereIn('status',['SUBMITTED','UNDER_REVIEW'])->exists(), 'V1 should be in admin action inbox');

        // Check admin notification created
        $adminNotifs = Notification::where('user_id',$this->admin->id)->where('type','DOCUMENT_SUBMITTED')->where('document_id',$doc->id)->count();
        $this->assertEquals(1, $adminNotifs, 'V1 submit must notify admins');

        // Check unread count via shared prop
        $resp = $this->actingAs($this->admin)->get(route('admin.inbox'));
        $unread = $resp->viewData('page')['props']['unreadNotificationsCount'] ?? null;
        // HandleInertiaRequests shares unread count
        fwrite(STDERR, "V1 unreadNotificationsCount after submit: ".json_encode($unread)."\n");

        // Admin reviews
        $this->actingAs($this->admin)->get(route('admin.documents.review', $doc->public_id))->assertOk();
        $this->actingAs($this->admin)->post(route('admin.reviews.store', $doc->public_id), ['annotations'=>[
            ['page_number'=>1,'x'=>10,'y'=>10,'width'=>null,'height'=>null,'stroke_points'=>[['x'=>10,'y'=>10],['x'=>20,'y'=>20]],'pressure'=>null,'color'=>'#ff0000','thickness'=>2,'annotation_type'=>'pen']
        ]])->assertRedirect();
        $doc->refresh();
        $this->assertEquals('REVIEWED', $doc->status);
        $uploaderNotif = Notification::where('user_id',$this->financeUser->id)->where('type','DOCUMENT_REVIEWED')->where('document_id',$doc->id)->exists();
        $this->assertTrue($uploaderNotif, 'Uploader must be notified when reviewed');

        // ---- V2: upload new version after reviewed ----
        $vCountBefore = $doc->versions()->count();
        $this->assertEquals(1, $vCountBefore);
        $this->actingAs($this->financeUser)->post(route('documents.version', $doc->public_id), [
            'pdf_file' => $this->validPdf('v2.pdf'),
        ])->assertRedirect();
        $doc->refresh();
        $this->assertEquals(2, $doc->versions()->count(), 'V2 should create second version');
        $this->assertEquals('DRAFT', $doc->status, 'V2 resets to DRAFT like V1 draft');
        $this->assertNull($doc->submitted_at, 'V2 clears submitted_at');
        $v2 = $doc->currentVersion;
        $this->assertEquals(2, $v2->version_number);
        $this->assertEquals('AVAILABLE', $v2->security_status, 'V2 scanned to AVAILABLE like V1');
        // Should NOT be in admin inbox while DRAFT
        $this->assertFalse(Document::where('id',$doc->id)->whereIn('status',['SUBMITTED','UNDER_REVIEW'])->exists(), 'V2 draft must NOT appear in admin inbox');
        $adminInboxAfterV2Draft = Document::whereIn('status',['SUBMITTED','UNDER_REVIEW'])->where('id',$doc->id)->count();
        $this->assertEquals(0, $adminInboxAfterV2Draft);
        // No extra admin notification yet
        $adminNotifsAfterV2Draft = Notification::where('user_id',$this->admin->id)->where('type','DOCUMENT_SUBMITTED')->where('document_id',$doc->id)->count();
        $this->assertEquals(1, $adminNotifsAfterV2Draft, 'No new admin notif while v2 is still draft');

        // Resubmit v2
        $notifCountBeforeResubmit = Notification::where('user_id',$this->admin->id)->count();
        $this->actingAs($this->financeUser)->post(route('documents.submit', $doc->public_id))->assertRedirect();
        $doc->refresh();
        $this->assertEquals('SUBMITTED', $doc->status, 'V2 after resubmit should be SUBMITTED like V1');
        $this->assertNotNull($doc->submitted_at);
        $this->assertTrue(Document::where('id',$doc->id)->whereIn('status',['SUBMITTED','UNDER_REVIEW'])->exists(), 'V2 after submit must be in admin inbox');
        $adminNotifsAfterV2Submit = Notification::where('user_id',$this->admin->id)->where('type','DOCUMENT_SUBMITTED')->where('document_id',$doc->id)->count();
        $this->assertEquals(2, $adminNotifsAfterV2Submit, 'V2 submit must create second admin notification');

        // Badge: unread count for admin should have increased
        $this->actingAs($this->admin);
        $unreadAfter = $this->get(route('admin.inbox'))->viewData('page')['props']['unreadNotificationsCount'];
        fwrite(STDERR, "Admin unread after V2 submit: ".json_encode($unreadAfter)."\n");
        $this->assertGreaterThan(0, $unreadAfter);

        // Admin can open review again, status moves to UNDER_REVIEW
        $this->actingAs($this->admin)->get(route('admin.documents.review', $doc->public_id))->assertOk();
        $doc->refresh();
        $this->assertEquals('UNDER_REVIEW', $doc->status);

        // Verify v2 reviewed again increments badge for uploader
        $resp2 = $this->actingAs($this->admin)->post(route('admin.reviews.store', $doc->public_id), [
            'annotations'=>[
                ['page_number'=>1,'stroke_points'=>[['x'=>10,'y'=>10],['x'=>20,'y'=>20]],'color'=>'#ff0000','thickness'=>2,'annotation_type'=>'pen']
            ]
        ]);
        // dump for debug if not redirect
        if ($resp2->status() !== 302) {
            fwrite(STDERR, "REVIEW2 status ".$resp2->status()." content: ".$resp2->getContent()."\n");
        }
        $resp2->assertRedirect();
        $doc->refresh();
        fwrite(STDERR, "After second review status: ".$doc->status." review count: ".Notification::where('user_id',$this->financeUser->id)->where('type','DOCUMENT_REVIEWED')->count()."\n");
        $this->assertEquals('REVIEWED', $doc->status);
        $uploaderNotif2 = Notification::where('user_id',$this->financeUser->id)->where('type','DOCUMENT_REVIEWED')->where('document_id',$doc->id)->count();
        $this->assertEquals(2, $uploaderNotif2, 'Second review must notify uploader again');

        // Verify version history preserved
        $this->assertEquals(2, $doc->versions()->count());
        $history = $this->actingAs($this->financeUser)->get(route('documents.show', $doc->public_id));
        $history->assertInertia(fn($p)=>$p->component('Documents/Show'));

        fwrite(STDERR, "=== V2 VERIFICATION PASSED: parity with V1 confirmed, admin inbox + review + notifications work ===\n");
    }

    public function test_every_increment_version_goes_properly_to_review(): void
    {
        Storage::fake('local');
        $category = Category::where('code','URGENT')->firstOrFail();
        // Create initial doc
        $this->actingAs($this->financeUser)->post(route('documents.store'), [
            'title'=>'Chain Doc',
            'category_id'=>$category->id,
            'department_id'=>$this->financeUser->department_id,
            'pdf_file'=>$this->validPdf('v1.pdf'),
        ])->assertRedirect();
        $doc = Document::where('title','Chain Doc')->firstOrFail();
        $this->actingAs($this->financeUser)->post(route('documents.submit',$doc->public_id))->assertRedirect();
        $doc->refresh();
        // Review v1
        $this->actingAs($this->admin)->get(route('admin.documents.review',$doc->public_id))->assertOk();
        $this->actingAs($this->admin)->post(route('admin.reviews.store',$doc->public_id), [
            'annotations'=>[['page_number'=>1,'stroke_points'=>[['x'=>10,'y'=>10],['x'=>20,'y'=>20]],'color'=>'#ff0000','thickness'=>2,'annotation_type'=>'pen']]
        ])->assertRedirect();
        $doc->refresh();
        $this->assertEquals('REVIEWED',$doc->status);
        $this->assertEquals(1, $doc->versions()->count());

        // Loop v2 through v5
        for ($v=2;$v<=5;$v++) {
            $prevAdminNotif = Notification::where('user_id',$this->admin->id)->where('type','DOCUMENT_SUBMITTED')->count();
            $prevUploaderNotif = Notification::where('user_id',$this->financeUser->id)->where('type','DOCUMENT_REVIEWED')->count();

            // Upload version v
            $resp = $this->actingAs($this->financeUser)->post(route('documents.version',$doc->public_id), [
                'pdf_file'=>$this->validPdf("v{$v}.pdf"),
            ]);
            $resp->assertRedirect();
            $doc->refresh();
            $this->assertEquals($v, $doc->versions()->count(), "Version count should be {$v} after uploading v{$v}");
            $this->assertEquals($v, $doc->currentVersion->version_number, "Current version should be {$v}");
            $this->assertEquals('DRAFT',$doc->status, "v{$v} upload must reset to DRAFT");
            $this->assertNull($doc->submitted_at, "v{$v} must clear submitted_at");
            $this->assertEquals('AVAILABLE',$doc->currentVersion->security_status);
            // Must NOT be in admin inbox yet
            $this->assertEquals(0, Document::where('id',$doc->id)->whereIn('status',['SUBMITTED','UNDER_REVIEW'])->count(), "v{$v} draft must not be in admin inbox");
            $this->assertEquals($prevAdminNotif, Notification::where('user_id',$this->admin->id)->where('type','DOCUMENT_SUBMITTED')->count(), "No new admin notif for draft v{$v}");

            // Submit v
            $this->actingAs($this->financeUser)->post(route('documents.submit',$doc->public_id))->assertRedirect();
            $doc->refresh();
            $this->assertEquals('SUBMITTED',$doc->status, "v{$v} after submit must be SUBMITTED");
            $this->assertNotNull($doc->submitted_at);
            $this->assertTrue(Document::where('id',$doc->id)->whereIn('status',['SUBMITTED','UNDER_REVIEW'])->exists(), "v{$v} submitted must be in admin inbox");
            $this->assertEquals($prevAdminNotif+1, Notification::where('user_id',$this->admin->id)->where('type','DOCUMENT_SUBMITTED')->count(), "v{$v} submit must notify admin");

            // Admin inbox visible
            $inbox = $this->actingAs($this->admin)->get(route('admin.inbox'));
            $inbox->assertInertia(fn($p)=>$p->component('Admin/Inbox'));

            // Open review - transitions to UNDER_REVIEW
            $this->actingAs($this->admin)->get(route('admin.documents.review',$doc->public_id))->assertOk();
            $doc->refresh();
            $this->assertEquals('UNDER_REVIEW',$doc->status, "Opening review for v{$v} must set UNDER_REVIEW");

            // Save review for v
            $this->actingAs($this->admin)->post(route('admin.reviews.store',$doc->public_id), [
                'annotations'=>[['page_number'=>1,'stroke_points'=>[['x'=>5,'y'=>5],['x'=>15,'y'=>15]],'color'=>'#111827','thickness'=>3,'annotation_type'=>'pen']]
            ])->assertRedirect();
            $doc->refresh();
            $this->assertEquals('REVIEWED',$doc->status, "After review v{$v} must be REVIEWED");
            $this->assertEquals($prevUploaderNotif+1, Notification::where('user_id',$this->financeUser->id)->where('type','DOCUMENT_REVIEWED')->count(), "Review v{$v} must notify uploader");

            fwrite(STDERR, "Version {$v} chain ok: admin notif ".($prevAdminNotif+1)." uploader notif ".($prevUploaderNotif+1)."\n");
        }
        // Final checks
        $doc->refresh();
        $this->assertEquals(5, $doc->versions()->count());
        $this->assertEquals(5, $doc->currentVersion->version_number);
        $this->assertEquals('REVIEWED',$doc->status);
        // History preserved
        $show = $this->actingAs($this->financeUser)->get(route('documents.show',$doc->public_id));
        $show->assertInertia(fn($p)=>$p->component('Documents/Show'));
        fwrite(STDERR, "=== EVERY INCREMENT VERSION CHAIN PASSED (v1..v5) ===\n");
    }

    public function test_notification_badge_semantics(): void
    {
        Storage::fake('local');
        $adminUnreadBefore = Notification::where('user_id',$this->admin->id)->where('is_read',false)->count();
        $this->assertEquals(0, $adminUnreadBefore);

        $catUrgent = Category::where('code','URGENT')->firstOrFail();
        $catNormal = Category::where('code','NORMAL')->firstOrFail();

        // Create 2 docs SUBMITTED
        foreach (['DocA','DocB'] as $title) {
            $this->actingAs($this->financeUser)->post(route('documents.store'), [
                'title'=>$title,
                'category_id'=>$catUrgent->id,
                'department_id'=>$this->financeUser->department_id,
                'pdf_file'=>$this->validPdf(),
            ]);
            $d = Document::where('title',$title)->first();
            $this->actingAs($this->financeUser)->post(route('documents.submit',$d->public_id));
        }
        // Check badge count via shared prop
        $resp = $this->actingAs($this->admin)->get(route('admin.inbox'));
        $props = $resp->viewData('page')['props'];
        $unread = $props['unreadNotificationsCount'];
        $this->assertEquals(2, $unread, 'Badge should show 2 unread');
        // Mark one read via notification controller
        $notif = Notification::where('user_id',$this->admin->id)->first();
        $this->post(route('notifications.read',$notif->public_id));
        $unread2 = $this->get(route('admin.inbox'))->viewData('page')['props']['unreadNotificationsCount'];
        $this->assertEquals(1, $unread2, 'Badge should decrement after marking read');
        // Mark all read
        $this->post(route('notifications.read-all'));
        $unread3 = $this->get(route('admin.inbox'))->viewData('page')['props']['unreadNotificationsCount'];
        $this->assertEquals(0, $unread3, 'Badge should be 0 after mark all read');

        fwrite(STDERR, "=== BADGE VERIFICATION PASSED ===\n");
    }
}
