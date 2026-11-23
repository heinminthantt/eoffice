<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('document_number_counters', function (Blueprint $table) {
            $table->unsignedInteger('year')->primary();
            $table->unsignedBigInteger('last_number')->default(0);
            $table->timestamps();
        });

        // Seed each year from the highest number already issued. This reads
        // the raw documents table, so soft-deleted rows count too: a number
        // that was ever issued is never reissued.
        $max = [];
        foreach (DB::table('documents')->pluck('document_number') as $number) {
            if (preg_match('/^DOC-(\d{4})-(\d+)$/', (string) $number, $m)) {
                $year = (int) $m[1];
                $seq = (int) $m[2];
                $max[$year] = max($max[$year] ?? 0, $seq);
            }
        }

        foreach ($max as $year => $seq) {
            DB::table('document_number_counters')->insert([
                'year' => $year,
                'last_number' => $seq,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('document_number_counters');
    }
};
