<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

// Drops the original role-enum CHECK from sqlite databases. Needed both
// for databases that already ran 000020 (which skipped sqlite) and fresh
// ones. Non-sqlite drivers are untouched (000020 covers them).
// No-ops gracefully when the CHECK is already gone.
return new class extends Migration
{
    public function up(): void
    {
        if (DB::getDriverName() !== 'sqlite') {
            return;
        }

        $create = DB::selectOne(
            "select sql from sqlite_master where type='table' and name='users'"
        )->sql;

        $fixed = preg_replace(
            '/"role" varchar check \("role" in \([^)]*\)\)/',
            '"role" varchar(20)',
            $create
        );

        if ($fixed === $create) {
            return; // already a plain string column — nothing to do.
        }

        $fixed = str_replace('CREATE TABLE "users"', 'CREATE TABLE "users_new"', $fixed);

        $indexes = DB::table('sqlite_master')
            ->where('type', 'index')
            ->where('tbl_name', 'users')
            ->where('sql', 'not like', '%sqlite_autoindex%')
            ->pluck('sql')
            ->all();

        DB::statement('PRAGMA foreign_keys=OFF');
        try {
            DB::statement($fixed);
            $cols = DB::getSchemaBuilder()->getColumnListing('users');
            $list = implode(',', array_map(fn ($c) => "\"{$c}\"", $cols));
            DB::statement("INSERT INTO \"users_new\" ({$list}) SELECT {$list} FROM \"users\"");
            DB::statement('DROP TABLE "users"');
            DB::statement('ALTER TABLE "users_new" RENAME TO "users"');
            foreach ($indexes as $sql) {
                DB::statement($sql);
            }
        } finally {
            DB::statement('PRAGMA foreign_keys=ON');
        }
    }

    public function down(): void
    {
        // Irreversible by design (data may already use new roles).
    }
};
