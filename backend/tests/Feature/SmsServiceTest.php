<?php

namespace Tests\Feature;

use App\Services\SmsService;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class SmsServiceTest extends TestCase
{
    public function test_log_driver_never_throws(): void
    {
        config(['sms.driver' => 'log']);
        SmsService::sendCode('+959111222333', '123456', 'login');
        $this->assertTrue(true);
    }

    public function test_unknown_driver_throws(): void
    {
        config(['sms.driver' => 'carrier-pigeon']);
        $this->expectException(\RuntimeException::class);
        SmsService::sendCode('+959111222333', '123456', 'login');
    }

    public function test_http_driver_posts_to_gateway(): void
    {
        config([
            'sms.driver' => 'http',
            'sms.http.url' => 'https://gateway.example.test/api/send',
            'sms.http.method' => 'POST',
            'sms.http.headers' => ['Authorization' => 'Bearer test-token'],
            'sms.http.to_field' => 'recipient',
            'sms.http.message_field' => 'text',
            'sms.http.extra' => ['sender' => 'SDR'],
            'sms.http.success_status' => 200,
        ]);
        Http::fake(['gateway.example.test/*' => Http::response('{"ok":true}', 200)]);

        SmsService::sendCode('+959111222333', '654321', 'login');

        Http::assertSent(fn ($req) => $req->url() === 'https://gateway.example.test/api/send'
            && $req['recipient'] === '+959111222333'
            && str_contains($req['text'], '654321')
            && $req['sender'] === 'SDR'
            && $req->header('Authorization') === ['Bearer test-token']);
    }

    public function test_http_driver_throws_on_gateway_error(): void
    {
        config([
            'sms.driver' => 'http',
            'sms.http.url' => 'https://gateway.example.test/api/send',
            'sms.http.success_status' => 200,
        ]);
        Http::fake(['gateway.example.test/*' => Http::response('boom', 500)]);

        // 500s throw through the HTTP client before our check runs —
        // either way the caller sees a failure, never a silent drop.
        $this->expectException(\Throwable::class);
        SmsService::sendCode('+959111222333', '654321', 'login');
    }

    public function test_http_driver_requires_url(): void
    {
        config(['sms.driver' => 'http', 'sms.http.url' => null]);
        $this->expectException(\Throwable::class);
        SmsService::sendCode('+959111222333', '654321', 'login');
    }
}
