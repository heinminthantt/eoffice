<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\VerificationCodeService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthSecurityTest extends TestCase
{
    use RefreshDatabase;

    private User $sysadmin;
    private User $admin;
    private User $uploader;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed();
        $this->sysadmin = User::where('email', 'sysadmin@sdr.local')->firstOrFail();
        $this->admin = User::where('email', 'admin@sdr.local')->firstOrFail();
        $this->uploader = User::where('email', 'fin@sdr.local')->firstOrFail();
    }

    public function test_system_admin_owns_user_management(): void
    {
        $this->actingAs($this->sysadmin)
            ->get(route('admin.users.index'))->assertOk();

        $this->actingAs($this->admin)
            ->get(route('admin.users.index'))->assertForbidden();

        $this->actingAs($this->uploader)
            ->get(route('admin.users.index'))->assertForbidden();
    }

    public function test_reviewer_cannot_sync_assignments_but_sysadmin_can(): void
    {
        $deptId = $this->admin->assignedDepartments()->first()->id;

        $this->actingAs($this->admin)
            ->post(route('admin.assignments.sync', $this->admin->id), ['department_ids' => [$deptId]])
            ->assertForbidden();

        // Departments moved to the system gate too.
        $this->actingAs($this->admin)
            ->get(route('admin.departments.index'))->assertForbidden();
        $this->actingAs($this->sysadmin)
            ->get(route('admin.departments.index'))->assertOk();

        $this->actingAs($this->sysadmin)
            ->post(route('admin.assignments.sync', $this->admin->id), ['department_ids' => [$deptId]])
            ->assertRedirect();
        $this->assertEquals([$deptId], $this->admin->fresh()->assignedDepartments()->pluck('departments.id')->all());
    }

    public function test_department_exclusivity_one_admin_only(): void
    {
        $deptId = $this->admin->assignedDepartments()->first()->id;
        $other = \App\Models\User::forceCreate([
            'name' => 'Second Admin',
            'email' => 'admin2@sdr.local',
            'password' => \Illuminate\Support\Facades\Hash::make('x'),
            'role' => 'admin',
            'is_active' => true,
        ]);

        // Second admin cannot take a held department.
        $this->actingAs($this->sysadmin)
            ->post(route('admin.assignments.sync', $other->id), ['department_ids' => [$deptId]])
            ->assertSessionHasErrors('department_ids');
        $this->assertEmpty($other->fresh()->assignedDepartments);

        // Hand-over: unassign first, then assign — both succeed.
        $this->actingAs($this->sysadmin)
            ->post(route('admin.assignments.sync', $this->admin->id), ['department_ids' => []])
            ->assertRedirect();
        $this->actingAs($this->sysadmin)
            ->post(route('admin.assignments.sync', $other->id), ['department_ids' => [$deptId]])
            ->assertRedirect();
        $this->assertEquals([$deptId], $other->fresh()->assignedDepartments()->pluck('departments.id')->all());
    }

    public function test_department_crud_is_system_only(): void
    {
        // Reviewers lost departments when it moved to the system gate.
        $this->actingAs($this->admin)
            ->post(route('admin.departments.store'), [
                'name' => 'Sneaky Dept', 'code' => 'SNK', 'sort_order' => 99,
            ])->assertForbidden();

        $this->actingAs($this->sysadmin)
            ->post(route('admin.departments.store'), [
                'name' => 'Audit Dept', 'code' => 'AUD', 'sort_order' => 99,
            ])->assertRedirect();
        $dept = \App\Models\Department::where('code', 'AUD')->firstOrFail();

        $this->actingAs($this->sysadmin)
            ->post(route('admin.departments.update', $dept->id), [
                'name' => 'Audit Dept', 'code' => 'AUD', 'sort_order' => 3, 'is_active' => true,
            ])->assertRedirect();
        $this->assertEquals(3, $dept->fresh()->sort_order);
    }

    public function test_individual_account_update(): void
    {
        $this->actingAs($this->sysadmin)
            ->post(route('admin.users.update', $this->uploader->id), [
                'name' => 'Finance Renamed',
                'phone' => '+959111222333',
            ])->assertRedirect();
        $fresh = $this->uploader->fresh();
        $this->assertEquals('Finance Renamed', $fresh->name);
        $this->assertEquals('+959111222333', $fresh->phone);

        // Uploaders keep a home department; admins reject one.
        $this->actingAs($this->sysadmin)
            ->post(route('admin.users.update', $this->uploader->id), ['department_id' => null])
            ->assertSessionHasErrors('department_id');
        $this->actingAs($this->sysadmin)
            ->post(route('admin.users.update', $this->admin->id), [
                'department_id' => $this->uploader->department_id,
            ])->assertSessionHasErrors('department_id');
    }

    public function test_password_change_requires_current_password(): void
    {
        $this->actingAs($this->uploader)
            ->post(route('password.change'), [
                'current_password' => 'wrong',
                'password' => 'NewSecure123!',
                'password_confirmation' => 'NewSecure123!',
            ])->assertSessionHasErrors('current_password');

        $this->actingAs($this->uploader)
            ->post(route('password.change'), [
                'current_password' => 'SecureUser2026!',
                'password' => 'NewSecure123!',
                'password_confirmation' => 'NewSecure123!',
            ])->assertRedirect();
        $this->assertTrue(\Illuminate\Support\Facades\Hash::check(
            'NewSecure123!', $this->uploader->fresh()->password
        ));
    }

    public function test_forgot_and_reset_password_by_code(): void
    {
        // Never enumerates: unknown email still 200s.
        $this->postJson(route('password.forgot'), ['email' => 'nobody@sdr.local'])
            ->assertOk();

        $code = VerificationCodeService::issue('password_reset', $this->uploader->email);

        $this->postJson(route('password.reset'), [
            'email' => $this->uploader->email,
            'code' => '000000',
            'password' => 'ResetSecure1!',
            'password_confirmation' => 'ResetSecure1!',
        ])->assertStatus(422);

        $this->postJson(route('password.reset'), [
            'email' => $this->uploader->email,
            'code' => $code,
            'password' => 'ResetSecure1!',
            'password_confirmation' => 'ResetSecure1!',
        ])->assertOk();
        $this->assertTrue(\Illuminate\Support\Facades\Hash::check(
            'ResetSecure1!', $this->uploader->fresh()->password
        ));
    }

    public function test_two_factor_login_step_up(): void
    {
        $this->uploader->update(['phone' => '+959111222333', 'two_factor_enabled' => true]);

        \Illuminate\Support\Facades\RateLimiter::clear('login|'.$this->uploader->email.'|127.0.0.1');

        // Password alone no longer logs in — challenge instead.
        $this->post(route('login.post'), [
            'email' => $this->uploader->email,
            'password' => 'SecureUser2026!',
        ])->assertRedirect(route('login'));
        $this->assertGuest();

        // Batch 7: the challenge is bound to an opaque token, not a user id.
        $challenge = VerificationCodeService::issueChallenge('2fa_login', (string) $this->uploader->id);
        $code = $challenge['code'];

        $this->post(route('2fa.verify'), ['challenge_token' => $challenge['challenge_token'], 'code' => '000000'])
            ->assertSessionHasErrors('code');
        $this->assertGuest();

        $this->post(route('2fa.verify'), ['challenge_token' => $challenge['challenge_token'], 'code' => $code])
            ->assertRedirect(route('dashboard'));
        $this->assertAuthenticatedAs($this->uploader);
    }

    public function test_two_factor_enrolment(): void
    {
        $code = VerificationCodeService::issue('2fa_enable', (string) $this->uploader->id, [
            'phone' => '+959444555666',
        ]);

        $this->actingAs($this->uploader)
            ->post(route('2fa.confirm'), ['code' => $code])
            ->assertRedirect();

        $fresh = $this->uploader->fresh();
        $this->assertTrue($fresh->two_factor_enabled);
        $this->assertEquals('+959444555666', $fresh->phone);
    }
}
