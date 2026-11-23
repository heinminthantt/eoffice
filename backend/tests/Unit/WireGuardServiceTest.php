<?php

namespace Tests\Unit;

use App\Services\WireGuardService;
use PHPUnit\Framework\TestCase;

class WireGuardServiceTest extends TestCase
{
    // WG-5: generated keys must be canonical WireGuard keys: 44-char base64
    // of 32 bytes, clamped per RFC 7748, with the public key derived from
    // the clamped private key via libsodium (not a second random value).
    public function test_generated_keypair_is_canonical_and_consistent(): void
    {
        $keys = WireGuardService::generateKeypair();

        $this->assertSame(44, strlen($keys['private']));
        $this->assertSame(44, strlen($keys['public']));

        $secret = base64_decode($keys['private'], true);
        $this->assertNotFalse($secret);
        $this->assertSame(32, strlen($secret));

        // Clamping bits: lowest 3 bits of byte 0 clear; byte 31 has its
        // highest bit clear and its second-highest bit set.
        $this->assertSame(0, ord($secret[0]) & 7);
        $this->assertSame(0, ord($secret[31]) & 128);
        $this->assertSame(64, ord($secret[31]) & 64);

        $this->assertSame(
            $keys['public'],
            base64_encode(sodium_crypto_scalarmult_base($secret)),
        );
    }

    public function test_generated_keypairs_are_unique(): void
    {
        $a = WireGuardService::generateKeypair();
        $b = WireGuardService::generateKeypair();
        $this->assertNotSame($a['private'], $b['private']);
        $this->assertNotSame($a['public'], $b['public']);
    }
}
