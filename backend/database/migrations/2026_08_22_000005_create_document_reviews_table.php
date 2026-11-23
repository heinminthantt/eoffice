<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('document_reviews', function (Blueprint $table) {
            $table->id();
            $table->foreignId('document_id')->constrained('documents')->cascadeOnDelete();
            $table->foreignId('document_version_id')->constrained('document_versions')->cascadeOnDelete();
            $table->foreignId('reviewer_id')->constrained('users');
            $table->string('reviewed_pdf_path')->nullable();
            $table->string('reviewed_pdf_hash', 64)->nullable();
            $table->integer('annotation_count')->default(0);
            $table->timestamp('started_at')->nullable();
            $table->timestamp('saved_at')->nullable();
            $table->timestamps();

            $table->index('document_id');
            $table->index('document_version_id');
            $table->index('reviewer_id');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('document_reviews');
    }
};
