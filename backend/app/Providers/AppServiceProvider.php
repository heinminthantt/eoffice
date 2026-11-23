<?php

namespace App\Providers;

use Illuminate\Support\ServiceProvider;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\URL;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        // Production must never deliver codes via the log drivers:
        // password-reset and 2FA codes would sit in log files in plaintext,
        // bypassing both factors for anyone with log access.
        if ($this->app->environment('production')) {
            $logDrivers = [];
            if (config('mail.default') === 'log') {
                $logDrivers[] = 'MAIL_MAILER=log';
            }
            if (config('sms.driver') === 'log') {
                $logDrivers[] = 'SMS_DRIVER=log';
            }
            if ($logDrivers) {
                throw new \RuntimeException(
                    'Refusing to boot in production with log delivery drivers ('.
                    implode(', ', $logDrivers).
                    '): verification and reset codes would be written to log files in plaintext. '.
                    'Configure a real mail/SMS driver.'
                );
            }
        }

        Schema::defaultStringLength(191);
        // HTTPS is forced in production only: locally APP_URL is plain
        // http://localhost:8000, and an unconditional forceScheme made every
        // generated local URL wrong.
        if ($this->app->environment('production')) {
            URL::forceScheme('https');
        }

        // Public IDs are UUIDs. Non-UUID segments (e.g. sequential /78)
        // match no route and 404 — without this Postgres throws 500
        // comparing a uuid column to '78' while sqlite just misses.
        // Patterns (not Bind) so withTrashed() trash routes keep working.
        $uuid = '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}';
        \Illuminate\Support\Facades\Route::pattern('document', $uuid);
        \Illuminate\Support\Facades\Route::pattern('notification', $uuid);

        \Illuminate\Support\Facades\Event::listen(
            \Illuminate\Auth\Events\Failed::class,
            function (\Illuminate\Auth\Events\Failed $event) {
                \App\Services\AuditLogService::log(
                    'LOGIN_FAILED',
                    $event->user?->id,
                    request: request()
                );
            }
        );
    }
}
