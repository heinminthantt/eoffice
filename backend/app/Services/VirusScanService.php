<?php

namespace App\Services;

use Illuminate\Support\Facades\Log;

class VirusScanService
{
    public static function scan(string $path): array
    {
        $socket = @fsockopen(env('CLAMAV_HOST', 'clamav'), (int) env('CLAMAV_PORT', 3310), $errno, $errstr, 5);

        if (!$socket) {
            // Fail-closed: scanner down = stay quarantined, never auto-approve.
            // Set CLAMAV_FAIL_OPEN=true only for local dev without a scanner.
            Log::warning('ClamAV not available, file held in quarantine');
            return env('CLAMAV_FAIL_OPEN', false)
                ? ['status' => 'AVAILABLE', 'threats' => []]
                : ['status' => 'QUARANTINED', 'threats' => []];
        }

        // clamd scans paths in ITS filesystem. When it runs in another
        // container, CLAMAV_SCAN_PREFIX maps our storage dir to the path
        // clamav sees (compose mounts the same volume at /scan).
        $scanPath = $path;
        $base = rtrim(storage_path('app/private'), '/');
        $prefix = rtrim((string) env('CLAMAV_SCAN_PREFIX', ''), '/');
        if ($prefix !== '' && str_starts_with($path, $base)) {
            $scanPath = $prefix.substr($path, strlen($base));
        }

        $command = "SCAN {$scanPath}\n";
        fwrite($socket, $command);
        // Read timeout: fsockopen's 5s only bounds the CONNECT. Without this,
        // a hung clamd blocks the scan job (and its worker) forever.
        stream_set_timeout($socket, 10);
        $response = (string) fgets($socket);
        $meta = stream_get_meta_data($socket);
        fclose($socket);

        if (!empty($meta['timed_out'])) {
            Log::warning('ClamAV read timed out, file held in quarantine', ['path' => $scanPath]);
            return ['status' => 'QUARANTINED', 'threats' => []];
        }

        if ($response === '') {
            Log::warning('ClamAV empty response, file held in quarantine', ['path' => $scanPath]);
            return ['status' => 'QUARANTINED', 'threats' => []];
        }

        if (str_contains($response, 'OK')) {
            return ['status' => 'AVAILABLE', 'threats' => []];
        }

        if (str_contains($response, 'FOUND')) {
            $threats = [];
            if (preg_match('/FOUND\s*(.+)/', $response, $matches)) {
                $threats[] = trim($matches[1]);
            }
            return ['status' => 'REJECTED_BY_SECURITY_SCAN', 'threats' => $threats];
        }

        return ['status' => 'QUARANTINED', 'threats' => []];
    }
}
