<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Hash;

class CreateSysadmin extends Command
{
    protected $signature = 'app:create-sysadmin
        {--email=sysadmin@sdr.local : Login email}
        {--name= : Display name}
        {--password= : Initial password (prompts if omitted)}';

    protected $description = 'Create (or repair) a system-admin account. Idempotent.';

    public function handle(): int
    {
        $email = $this->option('email');
        $password = $this->option('password') ?: $this->secret('Initial password (min 8 chars)');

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
        return self::SUCCESS;
    }
}
