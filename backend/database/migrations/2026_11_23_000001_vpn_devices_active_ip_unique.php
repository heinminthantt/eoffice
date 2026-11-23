<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * WG-1 fix: ip_address was unique across ALL rows, including revoked ones,
 * while WireGuardService::nextIp() only avoids IPs of active devices. After
 * any revocation, re-issuing tried to reuse the freed IP and died on the
 * unique index (500). Replace the global unique with a partial unique index
 * over active (revoked_at IS NULL) rows only, so a freed IP can be reused
 * but two active devices can never share one. Partial indexes use the same
 * syntax on PostgreSQL (production) and SQLite (tests).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('vpn_devices', function (Blueprint $table) {
            $table->dropUnique(['ip_address']);
        });
        DB::statement('CREATE UNIQUE INDEX vpn_devices_ip_address_active_unique ON vpn_devices (ip_address) WHERE revoked_at IS NULL');
    }

    public function down(): void
    {
        DB::statement('DROP INDEX IF EXISTS vpn_devices_ip_address_active_unique');
        Schema::table('vpn_devices', function (Blueprint $table) {
            $table->unique('ip_address');
        });
    }
};
