<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('documents', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->string('document_number')->unique();
            $table->string('title');
            $table->foreignId('department_id')->constrained('departments');
            $table->foreignId('category_id')->constrained('categories');
            $table->foreignId('uploader_id')->constrained('users');
            $table->enum('status', ['DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'REVIEWED'])->default('DRAFT');
            $table->foreignId('current_version_id')->nullable();
            $table->timestamp('submitted_at')->nullable();
            $table->timestamps();
            $table->softDeletes();

            $table->index('department_id');
            $table->index('category_id');
            $table->index('status');
            $table->index('uploader_id');
            $table->index('submitted_at');
            $table->index('created_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('documents');
    }
};
