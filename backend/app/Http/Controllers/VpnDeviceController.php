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
        // The label is interpolated into a comment line of the host wg0.conf
        // on export, so CR/LF/'#' are rejected here (and stripped again at
        // export time in WireGuardService::exportPeerBlocks()).
        $data = $request->validate(['label' => ['required', 'string', 'max:80', 'not_regex:/[\r\n#]/']]);
        if ($user->id === $request->user()->id) {
            return $this->backOrJson($request, 'Ask another system admin to issue your key (separation of duties).', 'error', 422);
        }
        if (! WireGuardService::serverConfigured()) {
            return $this->backOrJson($request, 'VPN is not configured on the server yet (server key / endpoint missing). Ask the server administrator to finish the WireGuard setup.', 'error', 503);
        }

        // Cap check + IP allocation run inside one locked transaction, so
        // concurrent requests cannot both pass the cap or pick the same IP.
        $result = DB::transaction(function () use ($user, $data, $request) {
            WireGuardService::lockForIssuance($user->id);
            $active = VpnDevice::where('user_id', $user->id)->whereNull('revoked_at')->count();
            if ($active >= 5) {
                return null;
            }
            $keys = WireGuardService::generateKeypair();
            $device = VpnDevice::forceCreate([
                'user_id' => $user->id,
                'label' => $data['label'],
                'public_key' => $keys['public'],
                'ip_address' => WireGuardService::nextIp(),
                'created_by' => $request->user()->id,
            ]);
            AuditLogService::log('VPN_ISSUED', $request->user()->id, null, null, [
                'account_id' => $user->id, 'device_id' => $device->id, 'ip' => $device->ip_address,
            ]);
            return [$device, $keys['private']];
        });
        if ($result === null) {
            return $this->backOrJson($request, 'Device limit reached (5). Revoke a lost one first.', 'error', 422);
        }
        [$device, $private] = $result;

        // ponytail: private leaves the server exactly once here; DB holds public only.
        return response()->json([
            'id' => $device->id,
            'ip_address' => $device->ip_address,
            'client_config' => WireGuardService::buildClientConfig($private, $device->ip_address),
            'notice' => 'Shown once — hand the QR/file to the user now. Server auto-syncs within a minute.',
        ], 201);
    }

    public function destroy(Request $request, VpnDevice $vpnDevice)
    {
        if ($vpnDevice->revoked_at !== null) {
            return $this->backOrJson($request, "{$vpnDevice->label} is already revoked.", 'error', 409);
        }
        $vpnDevice->update(['revoked_at' => now()]);
        AuditLogService::log('VPN_REVOKED', $request->user()->id, null, null, [
            'account_id' => $vpnDevice->user_id, 'device_id' => $vpnDevice->id, 'ip' => $vpnDevice->ip_address,
        ]);
        return $this->backOrJson($request, "{$vpnDevice->label} revoked. Run wg-sync-host.sh on the server.");
    }
}
