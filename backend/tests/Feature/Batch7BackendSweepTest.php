<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\VpnDevice;
use App\Services\VerificationCodeService;
use App\Services\WireGuardService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Tests\TestCase;

/**
 * Batch 7: 2FA challenge-token binding (S-4), WireGuard preshared keys
 * (WG-11), and the stronger password policy on admin-managed paths (S-8).
 */
class Batch7BackendSweepTest extends TestCase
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
        $this->uploader->update(['phone' => '+959111222333', 'two_factor_enabled' => true]);
    }

    // ---- S-4: the 2FA challenge is bound to an opaque token -------------

    public function test_login_response_carries_challenge_token_not_user_id(): void
    {
        RateLimiter::clear('login|'.$this->uploader->email.'|127.0.0.1');

        $res = $this->postJson(route('login.post'), [
            'email' => $this->uploader->email,
            'password' => 'SecureUser2026!',
        ]);

        $res->assertOk()
            ->assertJsonPath('two_factor_required', true)
            ->assertJsonStructure(['challenge_token'])
            ->assertJsonMissing(['user_id' => $this->uploader->id]);
        $this->assertGuest();
    }

    public function test_verify_with_user_id_and_no_token_fails(): void
    {
        $challenge = VerificationCodeService::issueChallenge('2fa_login', (string) $this->uploader->id);

        // The old contract: a bare enumerable user_id plus the right code.
        $this->postJson(route('2fa.verify'), [
            'user_id' => $this->uploader->id,
            'code' => $challenge['code'],
        ])->assertStatus(422);
        $this->assertGuest();
    }

    public function test_verify_with_forged_token_fails(): void
    {
        $challenge = VerificationCodeService::issueChallenge('2fa_login', (string) $this->uploader->id);

        $this->postJson(route('2fa.verify'), [
            'challenge_token' => str_repeat('a', 64),
            'code' => $challenge['code'],
        ])->assertStatus(422);
        $this->assertGuest();
    }

    public function test_verify_with_expired_token_fails(): void
    {
        $challenge = VerificationCodeService::issueChallenge('2fa_login', (string) $this->uploader->id);
        DB::table('verification_codes')
            ->where('purpose', '2fa_login')
            ->where('identifier', (string) $this->uploader->id)
            ->update(['expires_at' => now()->subMinute()]);

        $this->postJson(route('2fa.verify'), [
            'challenge_token' => $challenge['challenge_token'],
            'code' => $challenge['code'],
        ])->assertStatus(422);
        $this->assertGuest();
    }

    public function test_verify_with_correct_token_and_code_succeeds(): void
    {
        $challenge = VerificationCodeService::issueChallenge('2fa_login', (string) $this->uploader->id);

        $this->postJson(route('2fa.verify'), [
            'challenge_token' => 'wrong-token-first',
            'code' => $challenge['code'],
        ])->assertStatus(422);
        $this->assertGuest();

        $this->postJson(route('2fa.verify'), [
            'challenge_token' => $challenge['challenge_token'],
            'code' => $challenge['code'],
        ])->assertOk();
        $this->assertAuthenticatedAs($this->uploader);
    }

    // ---- WG-11: preshared keys --------------------------------------------

    public function test_issued_device_config_and_export_carry_preshared_key(): void
    {
        $res = $this->actingAs($this->sysadmin)->postJson(
            route('vpn.store', $this->uploader->id),
            ['label' => 'phone']
        );
        $res->assertCreated();
        $config = $res->json('client_config');
        $this->assertStringContainsString('PresharedKey = ', $config);

        $device = VpnDevice::where('user_id', $this->uploader->id)->firstOrFail();
        $this->assertNotEmpty($device->preshared_key);
        $this->assertSame(32, strlen(base64_decode($device->preshared_key, true)));
        // The PSK in the client config, the DB row and the host export agree.
        $this->assertStringContainsString('PresharedKey = '.$device->preshared_key, $config);
        $export = WireGuardService::exportPeerBlocks();
        $this->assertStringContainsString('PresharedKey = '.$device->preshared_key, $export);
    }

    public function test_legacy_device_without_preshared_key_exports_without_one(): void
    {
        $device = VpnDevice::forceCreate([
            'user_id' => $this->uploader->id,
            'label' => 'legacy',
            'public_key' => WireGuardService::generateKeypair()['public'],
            'preshared_key' => null,
            'ip_address' => '10.50.0.50',
            'created_by' => $this->sysadmin->id,
        ]);

        $export = WireGuardService::exportPeerBlocks();
        $this->assertStringContainsString($device->public_key, $export);
        $this->assertStringNotContainsString('PresharedKey', $export);

        $config = WireGuardService::buildClientConfig('PRIV', '10.50.0.50', null);
        $this->assertStringNotContainsString('PresharedKey', $config);
    }

    // ---- S-8: stronger passwords on admin-managed paths --------------------

    public function test_admin_create_rejects_weak_password_and_accepts_strong(): void
    {
        $deptId = $this->uploader->department_id;

        $this->actingAs($this->sysadmin)->post(route('admin.users.store'), [
            'name' => 'Weak Uploader',
            'email' => 'weak@sdr.local',
            'password' => 'onlylowercase1', // long enough, but no uppercase: fails mixedCase
            'role' => 'uploader',
            'department_id' => $deptId,
        ])->assertSessionHasErrors('password');
        $this->assertDatabaseMissing('users', ['email' => 'weak@sdr.local']);

        $this->actingAs($this->sysadmin)->post(route('admin.users.store'), [
            'name' => 'Strong Uploader',
            'email' => 'strong@sdr.local',
            'password' => 'StrongPass2026',
            'role' => 'uploader',
            'department_id' => $deptId,
        ])->assertRedirect(route('admin.users.index'));
        $this->assertDatabaseHas('users', ['email' => 'strong@sdr.local']);
    }

    public function test_admin_password_reset_rejects_weak_password(): void
    {
        $this->actingAs($this->sysadmin)->post(route('admin.users.update', $this->uploader->id), [
            'password' => 'short1A',
        ])->assertSessionHasErrors('password');
        $this->assertTrue(Hash::check('SecureUser2026!', $this->uploader->fresh()->password));
    }

    public function test_privileged_reset_by_code_requires_strong_password(): void
    {
        $code = VerificationCodeService::issue('password_reset', $this->admin->email);

        // The admin is privileged: a merely-8-char password is not enough,
        // and rejecting it must not consume the code.
        $this->postJson(route('password.reset'), [
            'email' => $this->admin->email,
            'code' => $code,
            'password' => 'weakpass1',
            'password_confirmation' => 'weakpass1',
        ])->assertStatus(422);

        $this->postJson(route('password.reset'), [
            'email' => $this->admin->email,
            'code' => $code,
            'password' => 'ResetStrong2026',
            'password_confirmation' => 'ResetStrong2026',
        ])->assertOk();
        $this->assertTrue(Hash::check('ResetStrong2026', $this->admin->fresh()->password));
    }
}
