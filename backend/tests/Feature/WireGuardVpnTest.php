<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\VpnDevice;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class WireGuardVpnTest extends TestCase
{
    use RefreshDatabase;

    private User $sysadmin;

    private User $target;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed();

        $this->sysadmin = User::where('email', 'sysadmin@sdr.local')->firstOrFail();
        $this->target = User::where('email', 'fin@sdr.local')->firstOrFail();

        // A fully configured server, unless a test overrides it.
        config([
            'wireguard.server_pubkey' => base64_encode(random_bytes(32)),
            'wireguard.endpoint' => '203.0.113.10:51820',
        ]);
    }

    private function issueDevice(string $label = 'Phone')
    {
        return $this->actingAs($this->sysadmin)
            ->postJson(route('admin.vpn.store', $this->target), ['label' => $label]);
    }

    // WG-1: re-issuing after a revoke must succeed (previously the freed IP
    // collided with the global unique index and the request 500'd).
    public function test_reissue_after_revoke_succeeds(): void
    {
        $first = $this->issueDevice('Phone')->assertCreated();
        $firstDevice = VpnDevice::where('user_id', $this->target->id)->firstOrFail();
        $this->assertSame($first->json('ip_address'), $firstDevice->ip_address);

        $this->actingAs($this->sysadmin)
            ->deleteJson(route('admin.vpn.destroy', $firstDevice))
            ->assertOk();
        $this->assertNotNull($firstDevice->fresh()->revoked_at);

        $second = $this->issueDevice('Phone replacement')->assertCreated();
        $active = VpnDevice::where('user_id', $this->target->id)->whereNull('revoked_at')->get();
        $this->assertCount(1, $active);
        $this->assertNotSame($firstDevice->id, $active->first()->id);
        $this->assertSame($second->json('ip_address'), $active->first()->ip_address);
    }

    // WG-4: the 5-device cap is enforced inside the issuing transaction;
    // filling the last slot and asking for one more must 422, sequentially.
    public function test_device_cap_is_enforced(): void
    {
        for ($i = 0; $i < 5; $i++) {
            VpnDevice::forceCreate([
                'user_id' => $this->target->id,
                'label' => "Seeded $i",
                'public_key' => base64_encode(random_bytes(32)),
                'ip_address' => '10.50.0.'.(10 + $i),
                'created_by' => $this->sysadmin->id,
            ]);
        }

        $this->issueDevice('One too many')->assertStatus(422);
        $this->assertSame(5, VpnDevice::where('user_id', $this->target->id)->whereNull('revoked_at')->count());
    }

    public function test_last_slot_then_cap(): void
    {
        for ($i = 0; $i < 4; $i++) {
            VpnDevice::forceCreate([
                'user_id' => $this->target->id,
                'label' => "Seeded $i",
                'public_key' => base64_encode(random_bytes(32)),
                'ip_address' => '10.50.0.'.(10 + $i),
                'created_by' => $this->sysadmin->id,
            ]);
        }

        $this->issueDevice('Fifth')->assertCreated();
        $this->issueDevice('Sixth')->assertStatus(422);
    }

    // WG-2: a label carrying a newline / config comment marker must never
    // reach the exported host config.
    public function test_label_with_newline_or_comment_marker_is_rejected(): void
    {
        $this->issueDevice("Bad\n[Peer]")->assertStatus(422);
        $this->issueDevice('Bad # comment')->assertStatus(422);
        $this->assertSame(0, VpnDevice::where('user_id', $this->target->id)->count());
    }

    // WG-6: no server pubkey configured means no broken config is issued.
    public function test_issuance_refused_when_server_pubkey_missing(): void
    {
        config(['wireguard.server_pubkey' => '']);

        $this->issueDevice('Phone')->assertStatus(503);
        $this->assertSame(0, VpnDevice::where('user_id', $this->target->id)->count());
    }

    // WG-11 (partial): re-revoking an already revoked device is a conflict,
    // and must not overwrite the original revoked_at timestamp.
    public function test_double_revoke_is_a_conflict_and_keeps_first_timestamp(): void
    {
        $this->issueDevice('Phone')->assertCreated();
        $device = VpnDevice::where('user_id', $this->target->id)->firstOrFail();

        $this->actingAs($this->sysadmin)
            ->deleteJson(route('admin.vpn.destroy', $device))
            ->assertOk();
        $firstRevokedAt = $device->fresh()->revoked_at;

        $this->actingAs($this->sysadmin)
            ->deleteJson(route('admin.vpn.destroy', $device))
            ->assertStatus(409);
        $this->assertEquals($firstRevokedAt, $device->fresh()->revoked_at);
    }
}
