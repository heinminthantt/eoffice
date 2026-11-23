<?php

namespace App\Services;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

/**
 * Single issuer/verifier for every 6-digit code flow (2FA login, 2FA
 * enrolment, password reset). Codes are random, hashed at rest, expire
 * fast, and burn after a few wrong guesses.
 */
class VerificationCodeService
{
    public const PURPOSES = ['2fa_login', '2fa_enable', 'password_reset'];

    public static function issue(string $purpose, string $identifier, ?array $payload = null): string
    {
        abort_unless(in_array($purpose, self::PURPOSES, true), 422, 'Unknown code purpose.');

        // One live code per purpose+identifier — re-sends invalidate the old one.
        DB::table('verification_codes')
            ->where('purpose', $purpose)
            ->where('identifier', $identifier)
            ->whereNull('consumed_at')
            ->delete();

        $code = (string) random_int(100000, 999999);

        DB::table('verification_codes')->insert([
            'purpose' => $purpose,
            'identifier' => $identifier,
            'code_hash' => Hash::make($code),
            'payload' => $payload ? json_encode($payload) : null,
            'expires_at' => now()->addMinutes((int) config('sms.code_ttl_minutes', 10)),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return $code;
    }

    /** Returns the unconsumed row on success (caller consumes it). */
    public static function check(string $purpose, string $identifier, string $code): ?object
    {
        $row = DB::table('verification_codes')
            ->where('purpose', $purpose)
            ->where('identifier', $identifier)
            ->whereNull('consumed_at')
            ->latest('id')
            ->first();

        if (!$row || now()->greaterThan($row->expires_at)) {
            return null;
        }

        if ((int) $row->attempts >= (int) config('sms.code_max_attempts', 5)) {
            return null;
        }

        if (!Hash::check($code, $row->code_hash)) {
            DB::table('verification_codes')->where('id', $row->id)->increment('attempts');
            return null;
        }

        return $row;
    }

    public static function consume(int $id): void
    {
        DB::table('verification_codes')->where('id', $id)->update([
            'consumed_at' => now(),
            'updated_at' => now(),
        ]);
    }
}
