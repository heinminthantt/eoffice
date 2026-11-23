<?php

namespace App\Services;

use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * SMS seam: the only place that knows how to send a text.
 * - `log` driver: writes codes to the log (dev default).
 * - `http` driver: posts to ANY telco gateway via SMS_HTTP_* env keys —
 *   no code changes when you switch vendors, only .env edits.
 */
class SmsService
{
    public static function sendCode(string $phone, string $code, string $purpose): void
    {
        $driver = config('sms.driver', 'log');

        if ($driver === 'http') {
            self::sendViaHttp($phone, $code);
            return;
        }

        if ($driver === 'log') {
            // ponytail: real gateway later; log line is greppable per phone.
            Log::info("[sms:{$purpose}] code for {$phone}: {$code}");
            return;
        }

        throw new \RuntimeException("Unknown SMS driver [{$driver}].");
    }

    private static function sendViaHttp(string $phone, string $code): void
    {
        $cfg = config('sms.http');
        $url = $cfg['url'] ?? null;
        abort_unless($url, 500, 'SMS_HTTP_URL is not configured.');

        $message = str_replace('{code}', $code, (string) config('sms.message_template'));
        $payload = array_merge($cfg['extra'] ?? [], [
            $cfg['to_field'] => $phone,
            $cfg['message_field'] => $message,
        ]);

        $response = Http::timeout(10)
            ->withHeaders($cfg['headers'] ?? [])
            ->{strtolower($cfg['method'] ?? 'post')}($url, $payload);

        $ok = $response->status() === (int) ($cfg['success_status'] ?? 200);
        $needle = $cfg['success_contains'] ?? null;
        if ($ok && $needle) {
            $ok = str_contains((string) $response->body(), $needle);
        }

        if (!$ok) {
            Log::warning('SMS gateway rejected the send', [
                'status' => $response->status(),
                'body' => substr((string) $response->body(), 0, 500),
            ]);
            throw new \RuntimeException('SMS gateway failed (HTTP '.$response->status().').');
        }
    }
}
