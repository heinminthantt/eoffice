<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('review_annotations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('document_version_id')->constrained('document_versions')->cascadeOnDelete();
            $table->foreignId('document_review_id')->constrained('document_reviews')->cascadeOnDelete();
            $table->foreignId('reviewer_id')->constrained('users');
            $table->integer('page_number');
            $table->decimal('x', 10, 4)->nullable();
            $table->decimal('y', 10, 4)->nullable();
            $table->decimal('width', 10, 4)->nullable();
            $table->decimal('height', 10, 4)->nullable();
            $table->json('stroke_points');
            $table->json('pressure')->nullable();
            $table->string('color', 7)->default('#000000');
            $table->decimal('thickness', 5, 2)->default(1.0);
            $table->enum('annotation_type', ['pen', 'highlighter', 'eraser']);
            $table->timestamps();

            $table->index('document_version_id');
            $table->index('document_review_id');
            $table->index('page_number');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('review_annotations');
    }
};
