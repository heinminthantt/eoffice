<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('document_reviews', function (Blueprint $table) {
            // GENERATED | FAILED | null (generation not finished / not run).
            // Lets FileController refuse to serve a failed artifact and lets
            // the UI distinguish "still generating" from "generation failed".
            $table->string('reviewed_pdf_status', 20)->nullable()->after('reviewed_pdf_hash');
        });

        // Pre-existing artifacts were stored by the old code path; treat
        // them as generated so current installs keep serving them.
        DB::table('document_reviews')
            ->whereNotNull('reviewed_pdf_path')
            ->update(['reviewed_pdf_status' => 'GENERATED']);
    }

    public function down(): void
    {
        Schema::table('document_reviews', function (Blueprint $table) {
            $table->dropColumn('reviewed_pdf_status');
        });
    }
};
