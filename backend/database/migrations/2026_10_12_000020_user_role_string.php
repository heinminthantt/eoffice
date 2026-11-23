<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

// Roles outgrew the original enum ('admin','uploader') — 'system_admin'
// manages accounts + assignments. Plain string keeps future roles free;
// application code (FormRequests/policies) owns the allowed set.
return new class extends Migration
{
    public function up(): void
    {
        $driver = DB::getDriverName();

        if ($driver === 'pgsql') {
            DB::statement('ALTER TABLE users DROP CONSTRAINT IF EXISTS users_role_check');
            DB::statement("ALTER TABLE users ALTER COLUMN role TYPE varchar(20) USING role::text");
            DB::statement("ALTER TABLE users ALTER COLUMN role SET DEFAULT 'uploader'");
        } elseif ($driver === 'mysql') {
            DB::statement("ALTER TABLE users MODIFY role VARCHAR(20) NOT NULL DEFAULT 'uploader'");
        }
        // sqlite: handled in 2026_10_12_000021 (table rebuild; this file had
        // already run on existing databases before sqlite was covered).
    }

    public function down(): void
    {
        // Irreversible by design (data may already use new roles).
    }
};
