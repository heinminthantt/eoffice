<?php

namespace App\Services;

use App\Models\VpnDevice;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use RuntimeException;

/**
 * WireGuard helper: generates per-device keypairs + /32 IPs.
 * Private keys are returned once and NEVER stored — only public_key + ip persist.
 * Host applies peers via `php artisan wg:export` + wg syncconf (see deploy/wg-sync-host.sh).
 */
class WireGuardService
{
    /**
     * Generate a WireGuard-compatible keypair (32 random bytes, X25519 pub).
     *
     * Single canonical path: libsodium only. The private key is clamped per
     * RFC 7748 (same as `wg genkey`) before encoding, and the public key is
     * derived from the clamped bytes, so every issued key is in the exact
     * form the WireGuard tools would produce. No shelling out to `wg`
     * (which also kept the private key out of process arguments).
     */
    public static function generateKeypair(): array
    {
        if (! function_exists('sodium_crypto_scalarmult_base')) {
            Log::error('WireGuard: libsodium unavailable, refusing to generate a device key.');
            throw new RuntimeException('VPN key generation is unavailable on this server (libsodium missing).');
        }
        $secret = random_bytes(32);
        // RFC 7748 clamping, identical to `wg genkey`.
        $secret[0] = chr(ord($secret[0]) & 248);
        $secret[31] = chr((ord($secret[31]) & 127) | 64);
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

    /** True only when a real server pubkey + endpoint are configured. */
    public static function serverConfigured(): bool
    {
        $pub = base64_decode((string) config('wireguard.server_pubkey', ''), true);
        if ($pub === false || strlen($pub) !== 32) {
            return false;
        }
        $endpoint = trim((string) config('wireguard.endpoint', ''));
        return $endpoint !== '' && ! str_contains($endpoint, 'YOUR_PUBLIC_IP');
    }

    /**
     * Serialise issuance. Call inside the issuing transaction: on PostgreSQL
     * an advisory xact lock makes IP allocation + the per-user cap check
     * atomic across concurrent requests; the row lock covers the user's
     * own device rows on other drivers.
     */
    public static function lockForIssuance(int $userId): void
    {
        if (DB::connection()->getDriverName() === 'pgsql') {
            DB::statement('SELECT pg_advisory_xact_lock(?)', [20261123]);
        }
        VpnDevice::where('user_id', $userId)->lockForUpdate()->get(['id']);
    }

    /** Next free host IP in the configured subnet among non-revoked devices. Call inside transaction. */
    public static function nextIp(): string
    {
        [$first, $last, $subnet] = self::usableHostRange();
        $taken = [];
        foreach (VpnDevice::active()->pluck('ip_address') as $ip) {
            $long = ip2long((string) $ip);
            if ($long !== false) {
                $taken[$long] = true;
            }
        }
        for ($host = $first; $host <= $last; $host++) {
            if (! isset($taken[$host])) {
                return long2ip($host);
            }
        }
        abort(422, "VPN subnet full ($subnet). Revoke a lost device first.");
    }

    /** [first usable host, last usable host, subnet string] from config (network+2 .. broadcast-1). */
    private static function usableHostRange(): array
    {
        $subnet = (string) config('wireguard.subnet', '10.50.0.0/24');
        [$addr, $prefix] = array_pad(explode('/', trim($subnet)), 2, '24');
        $prefix = max(1, min(30, (int) $prefix));
        $size = 1 << (32 - $prefix);
        $network = ip2long(trim($addr)) & (~($size - 1));
        return [$network + 2, $network + $size - 2, $subnet];
    }

    public static function buildClientConfig(string $privateKey, string $ip, ?string $presharedKey = null): string
    {
        if (! self::serverConfigured()) {
            throw new RuntimeException('WireGuard server is not configured (WG_SERVER_PUBKEY / WG_ENDPOINT). Refusing to issue a broken client config.');
        }
        $serverPub = (string) config('wireguard.server_pubkey');
        $endpoint = (string) config('wireguard.endpoint');
        $dns = (string) config('wireguard.dns', config('wireguard.server_address', '10.50.0.1'));
        $subnet = (string) config('wireguard.subnet', '10.50.0.0/24');
        $psk = $presharedKey ? "PresharedKey = $presharedKey\n" : '';
        return "[Interface]\nPrivateKey = $privateKey\nAddress = $ip/32\nDNS = $dns\n\n"
            ."[Peer]\nPublicKey = $serverPub\n{$psk}Endpoint = $endpoint\nAllowedIPs = $subnet\nPersistentKeepalive = 25\n";
    }

    /** Peer blocks for the host to syncconf (artisan wg:export). */
    public static function exportPeerBlocks(): string
    {
        $out = '';
        foreach (VpnDevice::with('user:id,name')->active()->orderBy('ip_address')->get() as $d) {
            // Defence in depth: the comment line lands in the host wg0.conf,
            // so strip anything that could break out of the comment (CR/LF/#)
            // even if a label or name predates the store-time validation.
            $name = self::sanitizeForConfigComment(($d->user->name ?? 'user')." #{$d->id} {$d->label}");
            $out .= "\n[Peer]\n# $name {$d->ip_address}\nPublicKey = {$d->public_key}\nAllowedIPs = {$d->ip_address}/32\n";
            // Legacy devices (pre-PSK) export without the line and keep working.
            if ($d->preshared_key) {
                $out .= "PresharedKey = {$d->preshared_key}\n";
            }
        }
        return $out;
    }

    private static function sanitizeForConfigComment(string $value): string
    {
        $value = str_replace(["\r", "\n", '#'], ' ', $value);
        $value = preg_replace('/[\x00-\x1F\x7F]/', ' ', $value);
        return trim(preg_replace('/\s+/', ' ', $value));
    }
}
