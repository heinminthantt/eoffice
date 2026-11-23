<?php

namespace App\Http\Controllers;

abstract class Controller
{
    use \Illuminate\Foundation\Auth\Access\AuthorizesRequests;

    /**
     * The Flutter client sends Accept: application/json, so it gets JSON
     * (and real 422s) while browser form posts keep redirect+flash.
     * Without this every app-side failure looked like success (silent 302).
     */
    protected function backOrJson(\Illuminate\Http\Request $request, string $message, string $field = 'message', int $status = 200)
    {
        if ($request->wantsJson()) {
            return response()->json(['message' => $message, 'field' => $field], $status);
        }
        return $status >= 400
            ? back()->withErrors([$field => $message])
            : back()->with('message', $message);
    }
}
