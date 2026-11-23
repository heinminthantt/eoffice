<?php

return [
    // 'log' writes codes to the Laravel log (dev default).
    // 'http' posts to any telco gateway — fill SMS_HTTP_* in .env.
    'driver' => env('SMS_DRIVER', 'log'),

    'code_ttl_minutes' => 10,
    'code_max_attempts' => 5,

    'message_template' => env(
        'SMS_MESSAGE_TEMPLATE',
        'Your verification code is: {code}. It expires in 10 minutes.'
    ),

    'http' => [
        'url' => env('SMS_HTTP_URL'),
        'method' => strtoupper(env('SMS_HTTP_METHOD', 'POST')), // POST|GET
        'headers' => json_decode(env('SMS_HTTP_HEADERS', '{}'), true) ?? [],
        'to_field' => env('SMS_HTTP_TO_FIELD', 'to'),
        'message_field' => env('SMS_HTTP_MESSAGE_FIELD', 'message'),
        // Extra gateway fields as JSON, e.g. {"sender":"SDR","api_key":"..."}.
        'extra' => json_decode(env('SMS_HTTP_EXTRA', '{}'), true) ?? [],
        'success_status' => (int) env('SMS_HTTP_SUCCESS_STATUS', 200),
        // Optional: gateway must include this substring in a 2xx body.
        'success_contains' => env('SMS_HTTP_SUCCESS_CONTAINS'),
    ],
];
