<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('phone', 20)->nullable()->unique()->after('email');
            $table->boolean('two_factor_enabled')->default(false)->after('is_active');
        });

        // One table for every short-code flow: 2FA login, 2FA enrolment,
        // password reset. Codes are hashed; payload carries context
        // (e.g. the phone being enrolled). No live SMS vendor is wired —
        // SmsService logs codes until the telco gateway docs land.
        Schema::create('verification_codes', function (Blueprint $table) {
            $table->id();
            $table->string('purpose', 32); // 2fa_login | 2fa_enable | password_reset
            $table->string('identifier', 255); // user id or email
            $table->string('code_hash');
            $table->json('payload')->nullable();
            $table->timestamp('expires_at');
            $table->unsignedTinyInteger('attempts')->default(0);
            $table->timestamp('consumed_at')->nullable();
            $table->timestamps();
            $table->index(['purpose', 'identifier']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('verification_codes');
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn(['phone', 'two_factor_enabled']);
        });
    }
};
