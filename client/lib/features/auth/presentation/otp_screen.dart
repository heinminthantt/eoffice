import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../notifications/data/notification_provider.dart';

/// Second login step: 6-digit SMS code after a correct password.
class OtpScreen extends ConsumerStatefulWidget {
  final String? challengeToken;
  const OtpScreen({super.key, this.challengeToken});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final challengeToken = widget.challengeToken ?? ref.read(authRepoProvider).pendingTwoFactorChallengeToken;
    if (challengeToken == null) {
      setState(() => _error = AppLocalizations.of(context)!.sessionExpired);
      return;
    }
    if (_code.text.trim().length != 6) {
      setState(() => _error = AppLocalizations.of(context)!.code6err);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ok = await ref.read(authRepoProvider).verifyTwoFactor(
            challengeToken: challengeToken,
            code: _code.text.trim(),
          );
      if (!ok) throw Exception('Invalid or expired code.');
      ref.invalidate(roleProvider);
      ref.invalidate(userNameProvider);
      ref.invalidate(userDeptProvider);
      ref.invalidate(userPhoneProvider);
      ref.invalidate(twoFactorProvider);
      ref.invalidate(notifPropsProvider);
      ref.invalidate(notifProvider);
      ref.invalidate(unreadCountProvider);
      final role = await ref.read(roleProvider.future);
      await appAuthGate.refresh(ref);
      if (!mounted) return;
      context.go(switch (role) {
        'admin' => '/admin/inbox',
        'system_admin' => '/admin/users',
        _ => '/',
      });
    } catch (e) {
      setState(() => _error = e.toString().replaceAll('Exception:', '').trim());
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
                  Container(
                    width: 48, height: 48,
                    decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(8)),
                    child: Icon(Icons.sms_outlined, size: 24, color: t.accentDeep),
                  ),
                  const SizedBox(height: 14),
                  Text('Check your phone', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: t.ink)),
                  const SizedBox(height: 4),
                  Text('Enter the 6-digit code sent by SMS. It expires in 10 minutes.',
                      style: TextStyle(fontSize: 13.5, color: t.ink2)),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(hintText: '••••••', counterText: ''),
                    onSubmitted: (_) => _verify(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: t.danger, fontSize: 13)),
                  ],
                  const SizedBox(height: 20),
                  GovButton.primary(
                    onPressed: _loading ? null : _verify,
                    isLoading: _loading,
                    isFullWidth: true,
                    child: Text(AppLocalizations.of(context)!.verifyBtn),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: Text(AppLocalizations.of(context)!.backResend),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
