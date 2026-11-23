<?php

namespace App\Http\Middleware;

use Illuminate\Http\Request;
use Inertia\Middleware;
use Tighten\Ziggy\Ziggy;

class HandleInertiaRequests extends Middleware
{
    protected $rootView = 'app';

    public function version(Request $request): ?string
    {
        return parent::version($request);
    }

    public function share(Request $request): array
    {
        return [
            ...parent::share($request),
            'auth' => [
                'user' => $request->user() ? [
                    'id' => $request->user()->id,
                    'public_id' => $request->user()->public_id,
                    'name' => $request->user()->name,
                    'email' => $request->user()->email,
                    'role' => $request->user()->role,
                    'phone' => $request->user()->phone,
                    'two_factor_enabled' => (bool) $request->user()->two_factor_enabled,
                    'department' => $request->user()->department ? [
                        'id' => $request->user()->department->id,
                        'name' => $request->user()->department->name,
                        'code' => $request->user()->department->code,
                    ] : null,
                ] : null,
            ],
            'ziggy' => fn () => [
                ...(new Ziggy)->toArray(),
                'location' => $request->url(),
            ],
            'flash' => [
                'message' => fn () => $request->session()->get('message'),
                'error' => fn () => $request->session()->get('error'),
            ],
            'unreadNotificationsCount' => fn () => $request->user()
                ? $request->user()->notifications()->where('is_read', false)->count()
                : 0,
        ];
    }
}
