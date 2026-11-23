<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('document_versions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('document_id')->constrained('documents')->cascadeOnDelete();
            $table->integer('version_number');
            $table->string('original_filename');
            $table->string('storage_path');
            $table->string('mime_type');
            $table->unsignedBigInteger('file_size');
            $table->string('sha256_hash', 64);
            $table->enum('security_status', ['QUARANTINED', 'SCANNING', 'AVAILABLE', 'REJECTED_BY_SECURITY_SCAN'])->default('QUARANTINED');
            $table->foreignId('uploaded_by')->constrained('users');
            $table->timestamp('uploaded_at');
            $table->timestamp('submitted_at')->nullable();
            $table->timestamps();

            $table->unique(['document_id', 'version_number']);
            $table->index('document_id');
            $table->index('uploaded_by');
        });

        // Added here (not in documents migration) so Postgres can create
        // the referenced table first.
        Schema::table('documents', function (Blueprint $table) {
            $table->foreign('current_version_id')->references('id')->on('document_versions')->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('documents', function (Blueprint $table) {
            $table->dropForeign(['current_version_id']);
        });
        Schema::dropIfExists('document_versions');
    }
};
