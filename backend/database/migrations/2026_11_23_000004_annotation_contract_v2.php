<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Annotation contract v2: allow line / rectangle / text annotation types
 * and store free-text payloads.
 *
 * The original table declared annotation_type as an enum (a varchar with
 * a CHECK constraint on PostgreSQL, a native ENUM on MySQL). Widening it
 * to a plain string is done with driver-specific SQL because column
 * change() support for enums varies; the application-level allowlist now
 * lives in StoreReviewRequest validation.
 */
return new class extends Migration
{
    public function up(): void
    {
        $driver = Schema::getConnection()->getDriverName();

        if ($driver === 'pgsql') {
            DB::statement('ALTER TABLE review_annotations DROP CONSTRAINT IF EXISTS review_annotations_annotation_type_check');
            DB::statement('ALTER TABLE review_annotations ALTER COLUMN annotation_type TYPE varchar(20)');
        } elseif ($driver === 'mysql' || $driver === 'mariadb') {
            DB::statement("ALTER TABLE review_annotations MODIFY annotation_type varchar(20) NOT NULL DEFAULT 'pen'");
        }

        Schema::table('review_annotations', function (Blueprint $table) {
            $table->text('text')->nullable();
            $table->decimal('font_size', 5, 2)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('review_annotations', function (Blueprint $table) {
            $table->dropColumn(['text', 'font_size']);
        });

        // Note: rows with v2 types cannot go back into the old enum; the
        // type column is intentionally left as a string on rollback.
    }
};
