<?php

namespace App\Http\Controllers;

use App\Http\Requests\LoginRequest;
use App\Models\User;
use App\Services\AuditLogService;
use App\Services\SmsService;
use App\Services\VerificationCodeService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\Rules\Password;
use Illuminate\Support\Facades\Hash;
use Inertia\Inertia;

class AuthController extends Controller
{
    public function loginForm()
    {
        return Inertia::render('Auth/Login');
    }

    public function login(LoginRequest $request)
    {
        $request->authenticate();
        $request->session()->regenerate();

        $user = Auth::user();

        // 2FA step-up: password was right, but don't establish the session
        // yet — issue an SMS code and let the client complete the challenge.
        if ($user->two_factor_enabled && $user->phone) {
            Auth::guard('web')->logout();
            // The challenge is bound to an opaque token, NOT the raw user id:
            // the client must present the token (plus the SMS code) to finish.
            $challenge = VerificationCodeService::issueChallenge('2fa_login', (string) $user->id);
            SmsService::sendCode($user->phone, $challenge['code'], 'login');

            AuditLogService::log('2FA_CHALLENGE_ISSUED', $user->id, request: $request);

            if ($request->wantsJson() || $request->header('X-Inertia')) {
                return response()->json([
                    'two_factor_required' => true,
                    'challenge_token' => $challenge['challenge_token'],
                ]);
            }
            return redirect()->route('login')
                ->with('challenge_token', $challenge['challenge_token'])
                ->withErrors(['code' => 'Enter the SMS code sent to your phone.']);
        }

        $user->update(['last_login_at' => now()]);

        AuditLogService::log('LOGIN_SUCCESS', $user->id, request: $request);

        return redirect()->intended(route('dashboard'));
    }

    /**
     * Complete a 2FA login challenge (no session yet — throttled, and bound
     * to the challenge token issued at the password step; a bare user_id is
     * no longer accepted, so the endpoint is not a code-only oracle for
     * enumerable account ids).
     */
    public function verifyTwoFactor(Request $request)
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'size:6'],
        ]);

        // App clients send the token in the body; the web flow carries it in
        // the session flash from the login redirect.
        $token = (string) ($request->input('challenge_token')
            ?? $request->session()->get('challenge_token')
            ?? '');
        $challenge = VerificationCodeService::resolveChallenge('2fa_login', $token);
        if (!$challenge) {
            return $this->codeError($request, 'Invalid or expired challenge. Please log in again.');
        }

        $user = User::findOrFail($challenge->identifier);

        if (!$user->is_active) {
            return $this->codeError($request, 'Account is inactive.');
        }

        $row = VerificationCodeService::check('2fa_login', (string) $user->id, $data['code']);
        if (!$row) {
            AuditLogService::log('2FA_FAILED', $user->id, request: $request);
            return $this->codeError($request, 'Invalid or expired code.');
        }
        VerificationCodeService::consume($row->id);

        Auth::login($user);
        $request->session()->regenerate();
        $user->update(['last_login_at' => now()]);

        AuditLogService::log('LOGIN_SUCCESS', $user->id, request: $request);

        if ($request->wantsJson() || $request->header('X-Inertia')) {
            return response()->json(['ok' => true]);
        }
        return redirect()->intended(route('dashboard'));
    }

    /** Step 1 of enrolment: send a code to the new phone number. */
    public function enableTwoFactor(Request $request)
    {
        $data = $request->validate([
            // E.164-ish; Myanmar mobiles (+959…) included.
            'phone' => ['required', 'string', 'regex:/^\+[1-9]\d{7,14}$/', 'unique:users,phone'],
        ]);

        $code = VerificationCodeService::issue('2fa_enable', (string) $request->user()->id, [
            'phone' => $data['phone'],
        ]);
        SmsService::sendCode($data['phone'], $code, 'enable');

        AuditLogService::log('2FA_ENABLE_STARTED', $request->user()->id, request: $request);

        return back()->with('message', 'Code sent. Enter it to finish enabling 2FA.');
    }

    /** Step 2: confirm the code → phone saved, 2FA on. */
    public function confirmTwoFactor(Request $request)
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'size:6'],
        ]);

        $user = $request->user();
        $row = VerificationCodeService::check('2fa_enable', (string) $user->id, $data['code']);
        if (!$row) {
            return back()->withErrors(['code' => 'Invalid or expired code.']);
        }
        VerificationCodeService::consume($row->id);

        $payload = json_decode($row->payload ?? '{}', true);
        $user->update([
            'phone' => $payload['phone'] ?? $user->phone,
            'two_factor_enabled' => true,
        ]);

        AuditLogService::log('2FA_ENABLED', $user->id, request: $request);

        return back()->with('message', 'Two-factor authentication enabled.');
    }

    public function disableTwoFactor(Request $request)
    {
        $request->validate(['password' => ['required', 'string', 'current_password']]);

        $request->user()->update(['two_factor_enabled' => false]);

        AuditLogService::log('2FA_DISABLED', $request->user()->id, request: $request);

        return back()->with('message', 'Two-factor authentication disabled.');
    }

    public function changePassword(Request $request)
    {
        $request->validate([
            'current_password' => ['required', 'string', 'current_password'],
            'password' => ['required', 'string', 'min:8', 'max:72', 'confirmed'],
        ]);

        $request->user()->update(['password' => Hash::make($request->password)]);

        AuditLogService::log('PASSWORD_CHANGED', $request->user()->id, request: $request);

        return back()->with('message', 'Password changed.');
    }

    /** Always 200 — never reveal whether the email exists. Code goes by mail. */
    public function forgotPassword(Request $request)
    {
        $request->validate(['email' => ['required', 'email']]);

        $user = User::where('email', $request->email)->first();
        if ($user) {
            $code = VerificationCodeService::issue('password_reset', $user->email);
            \Illuminate\Support\Facades\Mail::raw(
                "Your password reset code is: {$code}\nIt expires in 10 minutes.",
                fn ($m) => $m->to($user->email)->subject('Password reset code')
            );
            AuditLogService::log('PASSWORD_RESET_REQUESTED', $user->id, request: $request);
        }

        return response()->json(['message' => 'If the email exists, a reset code was sent.']);
    }

    public function resetPassword(Request $request)
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'code' => ['required', 'string', 'size:6'],
            'password' => ['required', 'string', 'min:8', 'max:72', 'confirmed'],
        ]);

        $user = User::where('email', $data['email'])->first();

        // Privileged accounts (admin / system_admin) reset to a stronger
        // policy than self-service users. Checked BEFORE the code so a weak
        // password never burns a valid reset code.
        if ($user && ($user->isAdmin() || $user->isSystemAdmin())) {
            $request->validate([
                'password' => ['required', 'string', 'max:72', 'confirmed',
                    Password::min(12)->mixedCase()->numbers()],
            ]);
        }

        $row = $user
            ? VerificationCodeService::check('password_reset', $user->email, $data['code'])
            : null;

        if (!$row) {
            return response()->json(['message' => 'Invalid or expired code.'], 422);
        }
        VerificationCodeService::consume($row->id);

        $user->update(['password' => Hash::make($data['password'])]);

        AuditLogService::log('PASSWORD_RESET', $user->id, request: $request);

        return response()->json(['message' => 'Password has been reset. Please log in.']);
    }

    public function logout(Request $request)
    {
        AuditLogService::log('LOGOUT', Auth::id(), request: $request);

        Auth::guard('web')->logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('login');
    }

    private function codeError(Request $request, string $message)
    {
        if ($request->wantsJson() || $request->header('X-Inertia')) {
            return response()->json(['message' => $message], 422);
        }
        return back()->withErrors(['code' => $message]);
    }
}
