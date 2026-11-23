<?php

namespace App\Services;

use App\Models\Document;

class DocumentNumberService
{
    public static function generate(): string
    {
        $year = now()->year;
        // Postgres forbids FOR UPDATE with aggregates: lock the latest row
        // of the year instead, then count. Must run inside a transaction
        // (DocumentController::store already does; unique key + 3-attempt
        // retry covers the residual race).
        Document::whereYear('created_at', $year)->orderByDesc('id')->lockForUpdate()->first();
        $count = Document::whereYear('created_at', $year)->count();

        return sprintf('DOC-%d-%06d', $year, $count + 1);
    }
}
