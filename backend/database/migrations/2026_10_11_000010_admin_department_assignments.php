<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('admin_department', function (Blueprint $table) {
            $table->id();
            $table->foreignId('admin_user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('department_id')->constrained('departments')->cascadeOnDelete();
            $table->timestamps();
            $table->unique(['admin_user_id', 'department_id']);
        });

        Schema::table('documents', function (Blueprint $table) {
            $table->boolean('is_broadcast')->default(false)->after('status');
        });

        // Backfill: existing admins keep access to everything (no lockout on deploy).
        $adminIds = DB::table('users')->where('role', 'admin')->pluck('id');
        $deptIds = DB::table('departments')->pluck('id');
        foreach ($adminIds as $adminId) {
            foreach ($deptIds as $deptId) {
                DB::table('admin_department')->insertOrIgnore([
                    'admin_user_id' => $adminId,
                    'department_id' => $deptId,
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);
            }
        }
    }

    public function down(): void
    {
        Schema::table('documents', function (Blueprint $table) {
            $table->dropColumn('is_broadcast');
        });
        Schema::dropIfExists('admin_department');
    }
};
