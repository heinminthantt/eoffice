import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';

/// Forgot password: 1) email → code by mail, 2) code + new password.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  bool _sent = false, _loading = false;
  String? _error, _info;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = AppLocalizations.of(context)!.emailRequired);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final msg = await ref.read(authRepoProvider).forgotPassword(_email.text.trim());
      if (!mounted) return;
      setState(() {
        _sent = true;
        _info = msg;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    if (_code.text.trim().length != 6) {
      setState(() => _error = AppLocalizations.of(context)!.code6err);
      return;
    }
    if (_pass.text.length < 8) {
      setState(() => _error = AppLocalizations.of(context)!.pwShort);
      return;
    }
    if (_pass.text != _confirm.text) {
      setState(() => _error = AppLocalizations.of(context)!.pwMismatch);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepoProvider).resetPassword(
            email: _email.text.trim(),
            code: _code.text.trim(),
            password: _pass.text,
            passwordConfirmation: _confirm.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.resetDone)),
      );
      context.go('/login');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return Scaffold(
      backgroundColor: t.canvas,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(GovSpace.radiusLg),
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Reset password', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: t.ink)),
                  const SizedBox(height: 4),
                  Text(_sent ? AppLocalizations.of(context)!.forgotSub2 : AppLocalizations.of(context)!.forgotSub1,
                      style: TextStyle(fontSize: 13.5, color: t.ink2)),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    enabled: !_sent,
                    decoration: InputDecoration(hintText: AppLocalizations.of(context)!.acctEmail, prefixIcon: Icon(Icons.alternate_email_rounded)),
                  ),
                  if (_sent) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(hintText: AppLocalizations.of(context)!.codeHint, counterText: ''),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _pass, obscureText: true, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.newPw)),
                    const SizedBox(height: 12),
                    TextField(controller: _confirm, obscureText: true, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.confirmPw)),
                  ],
                  if (_info != null) ...[
                    const SizedBox(height: 12),
                    Text(_info!, style: TextStyle(color: t.positiveDeep, fontSize: 13)),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: t.danger, fontSize: 13)),
                  ],
                  const SizedBox(height: 20),
                  GovButton.primary(
                    onPressed: _loading ? null : (_sent ? _reset : _send),
                    isLoading: _loading,
                    isFullWidth: true,
                    child: Text(_sent ? 'Reset password' : 'Send code'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(onPressed: () => context.go('/login'), child: Text(AppLocalizations.of(context)!.backSignin)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
