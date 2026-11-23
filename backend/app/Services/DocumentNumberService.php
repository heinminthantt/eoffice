<?php

namespace App\Services;

use Illuminate\Support\Facades\DB;

class DocumentNumberService
{
    /**
     * Next document number for the current year, e.g. DOC-2026-000042.
     *
     * Race-safe: a per-year counter row is incremented under lockForUpdate
     * inside the caller's transaction, so concurrent creates can never take
     * the same number, and force-deleting a document can never cause its
     * number to be reissued (the old count()+1 scheme could do both).
     * Must run inside a transaction (Document::creating callers do).
     */
    public static function generate(): string
    {
        $year = now()->year;

        DB::table('document_number_counters')->insertOrIgnore([
            'year' => $year,
            'last_number' => 0,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $row = DB::table('document_number_counters')
            ->where('year', $year)
            ->lockForUpdate()
            ->first();

        $next = (int) $row->last_number + 1;

        DB::table('document_number_counters')
            ->where('year', $year)
            ->update(['last_number' => $next, 'updated_at' => now()]);

        return sprintf('DOC-%d-%06d', $year, $next);
    }
}
