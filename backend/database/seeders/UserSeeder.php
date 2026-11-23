<?php

namespace Database\Seeders;

use App\Models\User;
use App\Models\Department;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class UserSeeder extends Seeder
{
    public function run(): void
    {
        // Departments first (UserSeeder may run standalone in tests).
        $departments = Department::all();

        // Admin — assigned to every department by default; narrow via
        // admin.assignments.sync when real admin↔dept mapping is known.
        $admin = User::forceCreate([
            'name' => 'Administrator',
            'email' => 'admin@sdr.local',
            'password' => Hash::make('SecureAdmin2026!'),
            'role' => 'admin',
            'department_id' => null,
            'is_active' => true,
        ]);
        $admin->assignedDepartments()->sync($departments->pluck('id')->all());

        // System admin — accounts + assignments only, no review queue.
        // Credentials: change immediately after first login.
        User::forceCreate([
            'name' => 'System Administrator',
            'email' => 'sysadmin@sdr.local',
            'password' => Hash::make('SysAdmin2026!ChangeMe'),
            'role' => 'system_admin',
            'department_id' => null,
            'is_active' => true,
        ]);

        foreach ($departments as $dept) {
            User::forceCreate([
                'name' => "{$dept->name} User",
                'email' => strtolower($dept->code) . "@sdr.local",
                'password' => Hash::make('SecureUser2026!'),
                'role' => 'uploader',
                'department_id' => $dept->id,
                'is_active' => true,
            ]);
        }
    }
}
