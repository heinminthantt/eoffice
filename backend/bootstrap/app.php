<?php

use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Middleware\AddLinkHeadersForPreloadedAssets;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) {
        // Behind Caddy on wg0 — trust X-Forwarded-* so IP/rate-limit/https
        // are correct, but only from loopback/private addresses (Caddy and
        // the Docker bridge live there). trustProxies('*') let any direct
        // client spoof X-Forwarded-For, poisoning audit-log IPs and
        // IP-keyed throttling. Note: the app port must stay unpublished in
        // production — Caddy is the only public entry point.
        $middleware->trustProxies(at: [
            '127.0.0.1', '::1',
            '10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16',
        ]);
        $middleware->web(append: [
            \App\Http\Middleware\HandleInertiaRequests::class,
            AddLinkHeadersForPreloadedAssets::class,
        ]);
        $middleware->throttleApi();
    })
    ->withExceptions(function (Exceptions $exceptions) {
        // Framework default rendering is production-safe when APP_DEBUG=false
        // (no stack traces leak). Keep empty — custom handlers broke 403s.
    })->create();
