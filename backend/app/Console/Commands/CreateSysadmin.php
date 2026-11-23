<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class CreateSysadmin extends Command
{
    protected $signature = 'app:create-sysadmin
        {--email=sysadmin@sdr.local : Login email}
        {--name= : Display name}
        {--password= : Initial password (or SYSADMIN_INITIAL_PASSWORD env; a random one is generated and printed once if neither is given)}';

    protected $description = 'Create (or repair) a system-admin account. Idempotent.';

    public function handle(): int
    {
        $email = $this->option('email');
        // No default password anywhere: explicit option/env wins, otherwise
        // generate a random one and print it exactly once below.
        $password = $this->option('password') ?: env('SYSADMIN_INITIAL_PASSWORD');
        $generated = false;
        if (!$password) {
            $password = Str::random(24);
            $generated = true;
        }

        if (strlen($password) < 8) {
            $this->error('Password must be at least 8 characters.');
            return self::FAILURE;
        }

        $user = User::withTrashed()->firstOrNew(['email' => $email]);
        $created = !$user->exists;
        $user->forceFill([
            'name' => $this->option('name') ?: 'System Administrator',
            'password' => Hash::make($password),
            'role' => 'system_admin',
            'department_id' => null,
            'is_active' => true,
        ]);
        if ($user->trashed()) {
            $user->restore();
        }
        $user->save();

        $this->info(($created ? 'Created' : 'Updated')." system admin: {$email}");
        if ($generated) {
            $this->warn("Generated initial password (shown once — store it now): {$password}");
        }
        return self::SUCCESS;
    }
}
