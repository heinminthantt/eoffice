<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('vpn_devices', function (Blueprint $table) {
            // WireGuard preshared key (symmetric, shared with the server, so
            // it is stored by design, unlike the client private key). Null on
            // legacy devices, which keep working without one.
            $table->string('preshared_key', 64)->nullable()->after('public_key');
        });
    }

    public function down(): void
    {
        Schema::table('vpn_devices', function (Blueprint $table) {
            $table->dropColumn('preshared_key');
        });
    }
};
