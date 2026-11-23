<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

// One department → at most one admin. Resolves existing overlaps by
// keeping the earliest assignment, then enforces it in the schema so
// no concurrent request can ever double-assign again.
return new class extends Migration
{
    public function up(): void
    {
        $dupes = DB::table('admin_department')
            ->select('department_id', DB::raw('MIN(id) as keep_id'))
            ->groupBy('department_id')
            ->havingRaw('COUNT(*) > 1')
            ->get();

        foreach ($dupes as $dupe) {
            $removed = DB::table('admin_department')
                ->where('department_id', $dupe->department_id)
                ->where('id', '!=', $dupe->keep_id)
                ->pluck('admin_user_id');
            DB::table('admin_department')
                ->where('department_id', $dupe->department_id)
                ->where('id', '!=', $dupe->keep_id)
                ->delete();
            \Illuminate\Support\Facades\Log::warning('Dropped overlapping admin assignment(s)', [
                'department_id' => $dupe->department_id,
                'kept_admin_user_id' => DB::table('admin_department')->where('id', $dupe->keep_id)->value('admin_user_id'),
                'removed_admin_user_ids' => $removed->all(),
            ]);
        }

        Schema::table('admin_department', function ($table) {
            $table->unique('department_id');
        });
    }

    public function down(): void
    {
        Schema::table('admin_department', function ($table) {
            $table->dropUnique(['department_id']);
        });
    }
};
