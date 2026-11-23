<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\VpnDevice;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Batch 6: one-tap self-service VPN (POST /vpn/my-device,
 * GET /vpn/my-device/status) and the admin users payload's vpn_active flag.
 */
class SelfServiceVpnTest extends TestCase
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
    }

    public function test_self_service_creates_device_only_for_self(): void
    {
        $res = $this->actingAs($this->target)
            ->postJson(route('vpn.my-device.store'), [
                'device_name' => 'Pixel phone',
                // Trying to aim the device at someone else must be ignored:
                // the route has no {user} parameter by design.
                'user_id' => $this->sysadmin->id,
            ])
            ->assertCreated()
            ->assertJsonStructure(['id', 'ip_address', 'client_config']);

        $this->assertStringContainsString('PrivateKey =', $res->json('client_config'));

        $device = VpnDevice::where('user_id', $this->target->id)->firstOrFail();
        $this->assertSame($this->target->id, $device->created_by);
        $this->assertSame('Pixel phone', $device->label);
        $this->assertSame(0, VpnDevice::where('user_id', $this->sysadmin->id)->count());
    }

    public function test_self_service_requires_authentication(): void
    {
        $this->postJson(route('vpn.my-device.store'))->assertUnauthorized();
        $this->getJson(route('vpn.my-device.status'))->assertUnauthorized();
    }

    public function test_self_service_respects_device_cap(): void
    {
        for ($i = 0; $i < 5; $i++) {
            VpnDevice::forceCreate([
                'user_id' => $this->target->id,
                'label' => "Seeded $i",
                'public_key' => base64_encode(random_bytes(32)),
                'ip_address' => '10.50.0.'.(10 + $i),
                'created_by' => $this->target->id,
            ]);
        }

        $this->actingAs($this->target)
            ->postJson(route('vpn.my-device.store'))
            ->assertStatus(422);
        $this->assertSame(5, VpnDevice::where('user_id', $this->target->id)->whereNull('revoked_at')->count());
    }

    public function test_status_never_contains_key_material(): void
    {
        $this->actingAs($this->target)
            ->getJson(route('vpn.my-device.status'))
            ->assertOk()
            ->assertJson(['has_active_device' => false]);

        $this->actingAs($this->target)
            ->postJson(route('vpn.my-device.store'))
            ->assertCreated();
        $device = VpnDevice::where('user_id', $this->target->id)->firstOrFail();

        $res = $this->actingAs($this->target)
            ->getJson(route('vpn.my-device.status'))
            ->assertOk()
            ->assertJson([
                'has_active_device' => true,
                'device_id' => $device->id,
                'ip_address' => $device->ip_address,
            ]);

        $body = $res->getContent();
        $this->assertStringNotContainsString('PrivateKey', $body);
        $this->assertStringNotContainsString('private_key', $body);
        // Not even the public key is exposed on this endpoint.
        $this->assertStringNotContainsString($device->public_key, $body);
    }

    public function test_self_service_label_is_sanitised(): void
    {
        $this->actingAs($this->target)
            ->postJson(route('vpn.my-device.store'), [
                'device_name' => "Phone\n# [Peer]\nPublicKey = injected",
            ])
            ->assertCreated();

        $label = VpnDevice::where('user_id', $this->target->id)->firstOrFail()->label;
        $this->assertStringNotContainsString("\n", $label);
        $this->assertStringNotContainsString('#', $label);
    }

    public function test_replace_issues_new_device_and_revokes_the_old_one(): void
    {
        $this->actingAs($this->target)
            ->postJson(route('vpn.my-device.store'))
            ->assertCreated();
        $first = VpnDevice::where('user_id', $this->target->id)->firstOrFail();

        $this->actingAs($this->target)
            ->postJson(route('vpn.my-device.store'), ['replace' => true])
            ->assertCreated();

        $this->assertNotNull($first->fresh()->revoked_at);
        $active = VpnDevice::where('user_id', $this->target->id)->whereNull('revoked_at')->get();
        $this->assertCount(1, $active);
        $this->assertNotSame($first->id, $active->first()->id);
    }

    public function test_admin_users_payload_has_vpn_active_boolean(): void
    {
        $vpnActiveForTarget = function () {
            $res = $this->actingAs($this->sysadmin)->getJson(route('admin.users.index'))->assertOk();
            $row = collect($res->json('data'))->firstWhere('email', $this->target->email);
            $this->assertNotNull($row, 'target user missing from admin users payload');
            $this->assertArrayHasKey('vpn_active', $row);
            return $row['vpn_active'];
        };

        $this->assertFalse($vpnActiveForTarget());

        $this->actingAs($this->target)
            ->postJson(route('vpn.my-device.store'))
            ->assertCreated();

        $this->assertTrue($vpnActiveForTarget());
    }
}
