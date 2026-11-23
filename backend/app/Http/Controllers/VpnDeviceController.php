<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Models\VpnDevice;
use App\Services\AuditLogService;
use App\Services\WireGuardService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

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

        try {
            [$device, $private] = $this->issueDevice($user, $data['label'], $request->user(), 'admin');
        } catch (ValidationException $e) {
            return $this->backOrJson($request, $e->validator->errors()->first(), 'error', 422);
        }

        // ponytail: private leaves the server exactly once here; DB holds public only.
        return response()->json([
            'id' => $device->id,
            'ip_address' => $device->ip_address,
            'client_config' => WireGuardService::buildClientConfig($private, $device->ip_address, $device->preshared_key),
            'notice' => 'Shown once — hand the QR/file to the user now. Server auto-syncs within a minute.',
        ], 201);
    }

    /**
     * One-tap self-service: the signed-in user sets up THIS device.
     * No admin, no label to invent, no other account reachable — the target
     * is always $request->user(). Label is auto-generated (client may send
     * a device_name hint) and sanitised here: on main the label flows into
     * the host wg0.conf comment via exportPeerBlocks(), so CR/LF/# must
     * never reach storage from this path (Batch 1 sanitises the admin path
     * on its branch).
     *
     * With replace=true the new device is issued FIRST and the user's other
     * active devices are revoked after — that order keeps re-issue working
     * even while ip_address is unique across revoked rows (WG-1; Batch 1's
     * partial-index migration removes that constraint at merge time).
     */
    public function storeSelf(Request $request)
    {
        $data = $request->validate([
            'device_name' => ['nullable', 'string', 'max:80'],
            'replace' => ['nullable', 'boolean'],
        ]);
        $user = $request->user();

        if (! WireGuardService::serverConfigured()) {
            return $this->backOrJson($request, 'VPN is not configured on the server yet (server key / endpoint missing). Ask the server administrator to finish the WireGuard setup.', 'error', 503);
        }

        $label = trim((string) preg_replace('/[\r\n#]+/', ' ', (string) ($data['device_name'] ?? '')));
        if ($label === '') {
            $label = 'My device';
        }
        $label = mb_substr($label, 0, 80);

        [$device, $private] = $this->issueDevice($user, $label, $user, 'self_service');

        if (!empty($data['replace'])) {
            $old = VpnDevice::where('user_id', $user->id)->whereNull('revoked_at')
                ->where('id', '!=', $device->id)->get();
            foreach ($old as $d) {
                $d->update(['revoked_at' => now()]);
                AuditLogService::log('VPN_REVOKED', $user->id, null, null, [
                    'account_id' => $user->id, 'device_id' => $d->id, 'ip' => $d->ip_address,
                    'channel' => 'self_service_replace',
                ]);
            }
        }

        return response()->json([
            'id' => $device->id,
            'ip_address' => $device->ip_address,
            'client_config' => WireGuardService::buildClientConfig($private, $device->ip_address, $device->preshared_key),
            'notice' => 'Shown once — this device stores it securely and never shows it again.',
        ], 201);
    }

    /**
     * Own VPN status for the in-app Connect screen. Key material is never
     * included — not even the public key — so this response is safe to log.
     */
    public function statusSelf(Request $request)
    {
        $device = VpnDevice::where('user_id', $request->user()->id)->whereNull('revoked_at')
            ->orderByDesc('id')->first(['id', 'label', 'ip_address', 'created_at']);

        return response()->json([
            'has_active_device' => $device !== null,
            'device_id' => $device?->id,
            'label' => $device?->label,
            'ip_address' => $device?->ip_address,
            'created_at' => $device?->created_at?->toIso8601String(),
        ]);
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
        // Same story as issuance: the host sync (wg-sync-host.sh, cron
        // --check) applies DB state automatically; nobody runs a script by
        // hand. Revocation takes effect at that next sync, within a minute.
        return $this->backOrJson($request, "{$vpnDevice->label} revoked. Server auto-syncs within a minute.");
    }

    /**
     * Shared issuance for the admin and self-service paths: same 5-device
     * cap, same transaction, same audit event. Returns [VpnDevice, privateKey].
     *
     * @throws ValidationException when the active-device cap is reached.
     */
    private function issueDevice(User $target, string $label, User $actor, string $channel): array
    {
        return DB::transaction(function () use ($target, $label, $actor, $channel) {
            // Cap check + IP allocation run inside one locked transaction, so
            // concurrent requests cannot both pass the cap or pick the same IP
            // (Batch 1's lockForIssuance, kept inside this shared helper).
            WireGuardService::lockForIssuance($target->id);
            $active = VpnDevice::where('user_id', $target->id)->active()->count();
            if ($active >= 5) {
                throw ValidationException::withMessages([
                    'device' => 'Device limit reached (5). Revoke a lost one first.',
                ]);
            }

            $keys = WireGuardService::generateKeypair();
            $device = VpnDevice::forceCreate([
                'user_id' => $target->id,
                'label' => $label,
                'public_key' => $keys['public'],
                'preshared_key' => WireGuardService::generatePresharedKey(),
                'ip_address' => WireGuardService::nextIp(),
                'created_by' => $actor->id,
            ]);
            AuditLogService::log('VPN_ISSUED', $actor->id, null, null, [
                'account_id' => $target->id, 'device_id' => $device->id, 'ip' => $device->ip_address,
                'channel' => $channel,
            ]);
            return [$device, $keys['private']];
        });
    }
}
