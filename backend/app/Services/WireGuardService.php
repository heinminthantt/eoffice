<?php

namespace App\Services;

use App\Models\VpnDevice;
use Illuminate\Support\Facades\DB;

/**
 * WireGuard helper: generates per-device keypairs + /32 IPs.
 * Private keys are returned once and NEVER stored — only public_key + ip persist.
 * Host applies peers via `php artisan wg:export` + wg syncconf (see deploy/wg-sync-host.sh).
 */
class WireGuardService
{
    /** Generate a WireGuard-compatible keypair (32 random bytes, X25519 pub). */
    public static function generateKeypair(): array
    {
        // Prefer the real wg binary when present (exact reference behavior).
        try {
            $priv = trim((string) shell_exec('wg genkey 2>/dev/null'));
            if (strlen($priv) === 44) {
                $pub = trim((string) shell_exec("echo '$priv' | wg pubkey 2>/dev/null"));
                if (strlen($pub) === 44) {
                    return ['private' => $priv, 'public' => $pub];
                }
            }
        } catch (\Throwable) {
        }
        // Pure-PHP fallback: identical crypto (X25519 base-point mult via libsodium).
        $secret = random_bytes(32);
        $pub = sodium_crypto_scalarmult_base($secret);
        return ['private' => base64_encode($secret), 'public' => base64_encode($pub)];
    }

    /**
     * Generate a WireGuard preshared key: 32 random bytes, base64. PSKs are
     * symmetric keys shared with the server, so unlike private keys they ARE
     * stored (vpn_devices.preshared_key) and appear in both configs. They are
     * NOT clamped: clamping applies to X25519 private keys only; `wg genpsk`
     * emits raw random bytes, and both peers must use the identical value.
     */
    public static function generatePresharedKey(): string
    {
        return base64_encode(random_bytes(32));
    }

    /** Next free 10.50.0.x (2..254) among non-revoked devices. Call inside transaction. */
    public static function nextIp(): string
    {
        $used = VpnDevice::active()->pluck('ip_address')->all();
        $taken = [];
        foreach ($used as $ip) {
            if (preg_match('/^10\.50\.0\.(\d+)$/', (string) $ip, $m)) {
                $taken[(int) $m[1]] = true;
            }
        }
        for ($i = 2; $i <= 254; $i++) {
            if (!isset($taken[$i])) {
                return "10.50.0.$i";
            }
        }
        abort(422, 'VPN subnet full (10.50.0.0/24). Revoke a lost device first.');
    }

    public static function buildClientConfig(string $privateKey, string $ip, ?string $presharedKey = null): string
    {
        $serverPub = (string) config('wireguard.server_pubkey', env('WG_SERVER_PUBKEY', ''));
        $endpoint = (string) config('wireguard.endpoint', env('WG_ENDPOINT', 'YOUR_PUBLIC_IP:51820'));
        $psk = $presharedKey ? "PresharedKey = $presharedKey\n" : '';
        return "[Interface]\nPrivateKey = $privateKey\nAddress = $ip/32\nDNS = 10.50.0.1\n\n"
            ."[Peer]\nPublicKey = $serverPub\n{$psk}Endpoint = $endpoint\nAllowedIPs = 10.50.0.0/24\nPersistentKeepalive = 25\n";
    }

    /** Peer blocks for the host to syncconf (artisan wg:export). */
    public static function exportPeerBlocks(): string
    {
        $out = '';
        foreach (VpnDevice::with('user:id,name')->active()->orderBy('ip_address')->get() as $d) {
            $name = addslashes(($d->user->name ?? 'user')." #{$d->id} {$d->label}");
            $out .= "\n[Peer]\n# $name {$d->ip_address}\nPublicKey = {$d->public_key}\nAllowedIPs = {$d->ip_address}/32\n";
            // Legacy devices (pre-PSK) export without the line and keep working.
            if ($d->preshared_key) {
                $out .= "PresharedKey = {$d->preshared_key}\n";
            }
        }
        return $out;
    }
}
