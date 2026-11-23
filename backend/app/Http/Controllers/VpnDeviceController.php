<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Models\VpnDevice;
use App\Services\AuditLogService;
use App\Services\WireGuardService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class VpnDeviceController extends Controller
{
    public function index(Request $request, User $user)
    {
        $devices = VpnDevice::where('user_id', $user->id)->orderByDesc('id')
            ->get(['id', 'label', 'public_key', 'ip_address', 'revoked_at', 'created_at']);
        return $request->wantsJson()
            ? response()->json(['devices' => $devices])
            : back()->with('devices', $devices);
    }

    /** Generate one device: private key returned ONCE, never stored. */
    public function store(Request $request, User $user)
    {
        $data = $request->validate(['label' => ['required', 'string', 'max:80']]);
        if ($user->id === $request->user()->id) {
            return $this->backOrJson($request, 'Ask another system admin to issue your key (separation of duties).', 'error', 422);
        }
        $active = VpnDevice::where('user_id', $user->id)->active()->count();
        if ($active >= 5) {
            return $this->backOrJson($request, 'Device limit reached (5). Revoke a lost one first.', 'error', 422);
        }

        $result = DB::transaction(function () use ($user, $data, $request) {
            $keys = WireGuardService::generateKeypair();
            $device = VpnDevice::forceCreate([
                'user_id' => $user->id,
                'label' => $data['label'],
                'public_key' => $keys['public'],
                'preshared_key' => WireGuardService::generatePresharedKey(),
                'ip_address' => WireGuardService::nextIp(),
                'created_by' => $request->user()->id,
            ]);
            AuditLogService::log('VPN_ISSUED', $request->user()->id, null, null, [
                'account_id' => $user->id, 'device_id' => $device->id, 'ip' => $device->ip_address,
            ]);
            return [$device, $keys['private']];
        });
        [$device, $private] = $result;

        // ponytail: private leaves the server exactly once here; DB holds public only.
        return response()->json([
            'id' => $device->id,
            'ip_address' => $device->ip_address,
            'client_config' => WireGuardService::buildClientConfig($private, $device->ip_address, $device->preshared_key),
            'notice' => 'Shown once — hand the QR/file to the user now. Server auto-syncs within a minute.',
        ], 201);
    }

    public function destroy(Request $request, VpnDevice $vpnDevice)
    {
        $vpnDevice->update(['revoked_at' => now()]);
        AuditLogService::log('VPN_REVOKED', $request->user()->id, null, null, [
            'account_id' => $vpnDevice->user_id, 'device_id' => $vpnDevice->id, 'ip' => $vpnDevice->ip_address,
        ]);
        // Same story as issuance: the host sync (wg-sync-host.sh, cron
        // --check) applies DB state automatically; nobody runs a script by
        // hand. Revocation takes effect at that next sync, within a minute.
        return $this->backOrJson($request, "{$vpnDevice->label} revoked. Server auto-syncs within a minute.");
    }
}
