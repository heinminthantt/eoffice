import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';

/// Security: change password + SMS two-factor enrolment. One screen for
/// every role — entries from the top bar on desktop and mobile alike.
class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});

  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  final _current = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _disablePass = TextEditingController();
  bool _pwSaving = false, _otpSending = false, _otpConfirming = false, _disabling = false;
  bool _confirmStep = false;
  String? _pwError, _pwOk, _otpError, _otpOk;

  @override
  void dispose() {
    _current.dispose();
    _pass.dispose();
    _confirm.dispose();
    _phone.dispose();
    _code.dispose();
    _disablePass.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (_pass.text.length < 8) {
      setState(() {
        _pwError = AppLocalizations.of(context)!.pwShort;
        _pwOk = null;
      });
      return;
    }
    if (_pass.text != _confirm.text) {
      setState(() {
        _pwError = AppLocalizations.of(context)!.pwMismatch;
        _pwOk = null;
      });
      return;
    }
    setState(() {
      _pwSaving = true;
      _pwError = null;
      _pwOk = null;
    });
    try {
      await ref.read(authRepoProvider).changePassword(
            currentPassword: _current.text,
            password: _pass.text,
            passwordConfirmation: _confirm.text,
          );
      _current.clear();
      _pass.clear();
      _confirm.clear();
      if (!mounted) return;
      setState(() => _pwOk = AppLocalizations.of(context)!.pwChanged);
    } catch (e) {
      if (mounted) setState(() => _pwError = e.toString().replaceAll('Exception:', '').trim());
    } finally {
      if (mounted) setState(() => _pwSaving = false);
    }
  }

  Future<void> _sendCode() async {
    if (_phone.text.trim().isEmpty) {
      setState(() {
        _otpError = AppLocalizations.of(context)!.phoneBad;
        _otpOk = null;
      });
      return;
    }
    setState(() {
      _otpSending = true;
      _otpError = null;
      _otpOk = null;
    });
    try {
      await ref.read(authRepoProvider).enableTwoFactor(_phone.text.trim());
      if (!mounted) return;
      setState(() {
        _confirmStep = true;
        _otpOk = AppLocalizations.of(context)!.codeSent;
      });
    } catch (e) {
      if (mounted) setState(() => _otpError = e.toString().replaceAll('Exception:', '').trim());
    } finally {
      if (mounted) setState(() => _otpSending = false);
    }
  }

  Future<void> _confirmCode() async {
    setState(() {
      _otpConfirming = true;
      _otpError = null;
      _otpOk = null;
    });
    try {
      await ref.read(authRepoProvider).confirmTwoFactor(_code.text.trim());
      ref.invalidate(twoFactorProvider);
      ref.invalidate(userPhoneProvider);
      _code.clear();
      if (!mounted) return;
      setState(() {
        _confirmStep = false;
        _otpOk = AppLocalizations.of(context)!.enabledOk;
      });
    } catch (e) {
      if (mounted) setState(() => _otpError = e.toString().replaceAll('Exception:', '').trim());
    } finally {
      if (mounted) setState(() => _otpConfirming = false);
    }
  }

  Future<void> _disable() async {
    setState(() {
      _disabling = true;
      _otpError = null;
      _otpOk = null;
    });
    try {
      await ref.read(authRepoProvider).disableTwoFactor(_disablePass.text);
      ref.invalidate(twoFactorProvider);
      _disablePass.clear();
      if (!mounted) return;
      setState(() => _otpOk = AppLocalizations.of(context)!.disabledOk);
    } catch (e) {
      if (mounted) setState(() => _otpError = e.toString().replaceAll('Exception:', '').trim());
    } finally {
      if (mounted) setState(() => _disabling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.gov;
    final twoFactor = ref.watch(twoFactorProvider).valueOrNull ?? false;
    final phone = ref.watch(userPhoneProvider).valueOrNull;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GovPageHeader(title: 'Security', subtitle: 'Password and two-factor sign-in.'),
          const SizedBox(height: 14),
          GovCard(
            child: InkWell(
              onTap: () => context.go('/settings/vpn'),
              child: Row(
                children: [
                  Icon(Icons.vpn_key_outlined, color: t.accentDeep),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.vpnMyTitle, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.ink)),
                        const SizedBox(height: 2),
                        Text(l10n.vpnMyHelp, style: TextStyle(fontSize: 13, color: t.ink2)),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: t.ink3),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          GovCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Change password', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.ink)),
                const SizedBox(height: 12),
                TextField(controller: _current, obscureText: true, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.curPw)),
                const SizedBox(height: 10),
                TextField(controller: _pass, obscureText: true, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.newPw)),
                const SizedBox(height: 10),
                TextField(controller: _confirm, obscureText: true, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.confirmPw)),
                if (_pwError != null) ...[
                  const SizedBox(height: 8),
                  Text(_pwError!, style: TextStyle(color: t.danger, fontSize: 13)),
                ],
                if (_pwOk != null) ...[
                  const SizedBox(height: 8),
                  Text(_pwOk!, style: TextStyle(color: t.positiveDeep, fontSize: 13)),
                ],
                const SizedBox(height: 12),
                GovButton.primary(onPressed: _pwSaving ? null : _changePassword, isLoading: _pwSaving, child: Text(AppLocalizations.of(context)!.changePw)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GovCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('SMS two-factor', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.ink)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: twoFactor ? t.positiveSoft : t.muted,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(twoFactor ? AppLocalizations.of(context)!.onB : AppLocalizations.of(context)!.offB,
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800,
                              color: twoFactor ? t.positiveDeep : t.ink2)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  twoFactor
                      ? (phone != null && phone.isNotEmpty ? l10n.onDesc(phone) : l10n.onDescNoPhone)
                      : l10n.offDesc,
                  style: TextStyle(fontSize: 13, color: t.ink2),
                ),
                const SizedBox(height: 12),
                if (!twoFactor) ...[
                  if (!_confirmStep) ...[
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(hintText: AppLocalizations.of(context)!.phoneHint),
                    ),
                    const SizedBox(height: 12),
                    GovButton.primary(onPressed: _otpSending ? null : _sendCode, isLoading: _otpSending, child: Text(AppLocalizations.of(context)!.sendCodeBtn)),
                  ] else ...[
                    TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(hintText: AppLocalizations.of(context)!.codeHint, counterText: ''),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        GovButton.primary(onPressed: _otpConfirming ? null : _confirmCode, isLoading: _otpConfirming, child: Text(AppLocalizations.of(context)!.confirmEnable)),
                        const SizedBox(width: 10),
                        TextButton(onPressed: () => setState(() => _confirmStep = false), child: Text(AppLocalizations.of(context)!.backB)),
                      ],
                    ),
                  ],
                ] else ...[
                  TextField(controller: _disablePass, obscureText: true, decoration: InputDecoration(hintText: AppLocalizations.of(context)!.disableHint)),
                  const SizedBox(height: 12),
                  GovButton.danger(onPressed: _disabling ? null : _disable, isLoading: _disabling, child: Text(AppLocalizations.of(context)!.turnOff)),
                ],
                if (_otpError != null) ...[
                  const SizedBox(height: 8),
                  Text(_otpError!, style: TextStyle(color: t.danger, fontSize: 13)),
                ],
                if (_otpOk != null) ...[
                  const SizedBox(height: 8),
                  Text(_otpOk!, style: TextStyle(color: t.positiveDeep, fontSize: 13)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
