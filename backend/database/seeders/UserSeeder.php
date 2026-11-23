<?php

namespace Database\Seeders;

use App\Models\User;
use App\Models\Department;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;
use RuntimeException;

class UserSeeder extends Seeder
{
    public function run(): void
    {
        // Departments first (UserSeeder may run standalone in tests).
        $departments = Department::all();
        $passwords = $this->seedPasswords();

        // Admin — assigned to every department by default; narrow via
        // admin.assignments.sync when real admin↔dept mapping is known.
        $admin = User::forceCreate([
            'name' => 'Administrator',
            'email' => 'admin@sdr.local',
            'password' => Hash::make($passwords['admin']),
            'role' => 'admin',
            'department_id' => null,
            'is_active' => true,
        ]);
        $admin->assignedDepartments()->sync($departments->pluck('id')->all());

        // System admin — accounts + assignments only, no review queue.
        User::forceCreate([
            'name' => 'System Administrator',
            'email' => 'sysadmin@sdr.local',
            'password' => Hash::make($passwords['system_admin']),
            'role' => 'system_admin',
            'department_id' => null,
            'is_active' => true,
        ]);

        foreach ($departments as $dept) {
            User::forceCreate([
                'name' => "{$dept->name} User",
                'email' => strtolower($dept->code) . "@sdr.local",
                'password' => Hash::make($passwords['uploader']),
                'role' => 'uploader',
                'department_id' => $dept->id,
                'is_active' => true,
            ]);
        }
    }

    /**
     * Seed passwords come from env (SEED_ADMIN_PASSWORD,
     * SEED_SYSADMIN_PASSWORD, SEED_UPLOADER_PASSWORD). Outside local/testing
     * a missing value aborts the seed: a password literal in this repo would
     * be a working credential for every seeded account. Local/testing keep
     * throwaway defaults so `migrate --seed` and the test suite still work.
     */
    private function seedPasswords(): array
    {
        $passwords = [
            'admin' => env('SEED_ADMIN_PASSWORD'),
            'system_admin' => env('SEED_SYSADMIN_PASSWORD'),
            'uploader' => env('SEED_UPLOADER_PASSWORD'),
        ];

        if (app()->environment(['local', 'testing'])) {
            return [
                'admin' => $passwords['admin'] ?: 'SecureAdmin2026!',
                'system_admin' => $passwords['system_admin'] ?: 'SysAdmin2026!ChangeMe',
                'uploader' => $passwords['uploader'] ?: 'SecureUser2026!',
            ];
        }

        $missing = array_keys(array_filter($passwords, fn ($v) => empty($v)));
        if ($missing) {
            $vars = implode(', ', array_map(
                fn ($k) => 'SEED_' . strtoupper($k) . '_PASSWORD',
                $missing
            ));
            throw new RuntimeException(
                "UserSeeder aborted: set {$vars} in the environment before seeding outside local/testing."
            );
        }

        return $passwords;
    }
}
