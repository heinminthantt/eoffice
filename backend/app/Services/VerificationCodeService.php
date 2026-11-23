<?php

namespace App\Services;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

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

    /**
     * Issue a code bound to an opaque challenge token. The client completes
     * the flow with the token, never with a raw user id: the token is random,
     * single-flow, and only its SHA-256 hash is stored (on the code row, so
     * it shares the code's ~10-minute expiry and dies when it is consumed).
     * Returns an array with the plain code and the challenge token.
     */
    public static function issueChallenge(string $purpose, string $identifier): array
    {
        $code = self::issue($purpose, $identifier);

        $token = Str::random(64);
        DB::table('verification_codes')
            ->where('purpose', $purpose)
            ->where('identifier', $identifier)
            ->whereNull('consumed_at')
            ->update([
                'challenge_token_hash' => hash('sha256', $token),
                'updated_at' => now(),
            ]);

        return ['code' => $code, 'challenge_token' => $token];
    }

    /** Resolve a challenge token to its live code row (null if forged/expired). */
    public static function resolveChallenge(string $purpose, string $token): ?object
    {
        if ($token === '') {
            return null;
        }

        $row = DB::table('verification_codes')
            ->where('purpose', $purpose)
            ->where('challenge_token_hash', hash('sha256', $token))
            ->whereNull('consumed_at')
            ->latest('id')
            ->first();

        if (!$row || now()->greaterThan($row->expires_at)) {
            return null;
        }

        return $row;
    }

    /** Returns the unconsumed row on success (caller consumes it). */
    public static function check(string $purpose, string $identifier, string $code): ?object
    {
        // Locked transaction, increment BEFORE comparing: every guess costs
        // an attempt, parallel guesses serialise on the row lock, and the
        // code burns as soon as the incremented count passes the limit.
        // (Previously read-then-increment, which parallel requests could race
        // past the burn limit.)
        return DB::transaction(function () use ($purpose, $identifier, $code) {
            $row = DB::table('verification_codes')
                ->where('purpose', $purpose)
                ->where('identifier', $identifier)
                ->whereNull('consumed_at')
                ->latest('id')
                ->lockForUpdate()
                ->first();

            if (!$row || now()->greaterThan($row->expires_at)) {
                return null;
            }

            $attempts = (int) $row->attempts + 1;
            DB::table('verification_codes')->where('id', $row->id)->update([
                'attempts' => $attempts,
                'updated_at' => now(),
            ]);

            if ($attempts > (int) config('sms.code_max_attempts', 5)) {
                return null;
            }

            if (!Hash::check($code, $row->code_hash)) {
                return null;
            }

            return $row;
        });
    }

    public static function consume(int $id): void
    {
        DB::table('verification_codes')->where('id', $id)->update([
            'consumed_at' => now(),
            'updated_at' => now(),
        ]);
    }
}
