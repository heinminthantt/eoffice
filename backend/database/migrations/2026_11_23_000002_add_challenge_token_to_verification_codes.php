<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('verification_codes', function (Blueprint $table) {
            // SHA-256 hash of the opaque challenge token that binds a code
            // flow (2FA login) to the client that passed the password step.
            $table->string('challenge_token_hash', 64)->nullable()->index()->after('code_hash');
        });
    }

    public function down(): void
    {
        Schema::table('verification_codes', function (Blueprint $table) {
            $table->dropColumn('challenge_token_hash');
        });
    }
};
