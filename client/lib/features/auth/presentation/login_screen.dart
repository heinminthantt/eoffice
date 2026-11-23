import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/gov_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/lang_toggle.dart';
import '../../notifications/data/notification_provider.dart';

final authProvider = authRepoProvider;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  bool _obscured = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final l10n = AppLocalizations.of(context)!;
    if (_email.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _error = l10n.enterBoth);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await ref.read(authProvider).login(
            email: _email.text.trim(),
            password: _pass.text,
          );
      if (result == 'two_factor') {
        if (!mounted) return;
        final challengeToken = ref.read(authProvider).pendingTwoFactorChallengeToken;
        context.go('/otp', extra: {'challengeToken': challengeToken});
        return;
      }
      ref.invalidate(roleProvider);
      ref.invalidate(userNameProvider);
      ref.invalidate(userDeptProvider);
      ref.invalidate(userPhoneProvider);
      ref.invalidate(twoFactorProvider);
      // ponytail: drop previous account's cached notifications — otherwise
      // an uploader logging in after an admin sees the admin's Alerts.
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
      final l10n = AppLocalizations.of(context)!;
      final msg = e.toString().replaceAll('Exception:', '').trim();
      // Never show raw platform internals (e.g. libsecret D-Bus errors) —
      // map transport/platform failures to one friendly line.
      final transport = msg.contains('Connection refused') ||
          msg.contains('SocketException') ||
          msg.contains('PlatformException') ||
          msg.contains('libsecret') ||
          msg.contains('MissingPluginException');
      setState(() => _error = transport ? l10n.noServer : msg);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.gov.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          // Vertical tablets (700–899px) get the bare card: the compact
          // brand banner above it just pushes the form off-screen.
          final showBrandAbove = constraints.maxWidth < GovBreakpoints.compactMax;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 880 : 440),
                child: wide ? _wideLayout() : _narrowLayout(showBrandAbove: showBrandAbove),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _wideLayout() {
    final t = context.gov;
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(GovSpace.radiusLg),
        border: Border.all(color: t.border),
      ),
      // ponytail: IntrinsicHeight is required here — Row+stretch inside a
      // scroll view has unbounded height and crashes layout. One extra
      // pass on a static card; not a per-frame hot path.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 5, child: _BrandPanel()),
            Expanded(flex: 6, child: Padding(padding: const EdgeInsets.all(32), child: _form())),
          ],
        ),
      ),
    );
  }

  Widget _narrowLayout({bool showBrandAbove = true}) {
    final t = context.gov;
    return Column(
      children: [
        if (showBrandAbove) ...[
          const _BrandHeaderCompact(),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(GovSpace.radiusLg),
            border: Border.all(color: t.border),
          ),
          child: _form(),
        ),
        const SizedBox(height: 14),
        Text(AppLocalizations.of(context)!.internalOnly,
            style: TextStyle(fontSize: 11, color: t.ink3)),
      ],
    );
  }

  Widget _form() {
    final t = context.gov;
    final text = Theme.of(context).textTheme;
    final label = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.ink2);
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Welcome back', style: text.displaySmall?.copyWith(fontSize: 22)),
          const SizedBox(height: 4),
          Text('Sign in to continue your work.', style: text.bodyMedium),
          const SizedBox(height: 22),
          Text('Email', style: label),
          const SizedBox(height: 6),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            decoration: InputDecoration(hintText: AppLocalizations.of(context)!.emailHint, prefixIcon: Icon(Icons.alternate_email_rounded)),
          ),
          const SizedBox(height: 14),
          Text('Password', style: label),
          const SizedBox(height: 6),
          TextField(
            controller: _pass,
            obscureText: _obscured,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) => _login(),
            decoration: InputDecoration(
              hintText: AppLocalizations.of(context)!.passHint,
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                icon: Icon(_obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                tooltip: _obscured ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscured = !_obscured),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: GovMotion.fast,
            child: _error == null
                ? const SizedBox.shrink()
                : Container(
                    key: ValueKey(_error),
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: t.dangerSoft, border: Border.all(color: t.dangerLine), borderRadius: BorderRadius.circular(GovSpace.radiusSm)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 18, color: t.danger),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_error!, style: TextStyle(color: t.dangerDeep, fontSize: 13, height: 1.4))),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 20),
          GovButton.primary(
            onPressed: _loading ? null : _login,
            isLoading: _loading,
            isFullWidth: true,
            child: Text(AppLocalizations.of(context)!.signin),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.go('/forgot-password'),
              child: Text(AppLocalizations.of(context)!.forgotQ),
            ),
          ),
          const SizedBox(height: 8),
          const Center(child: LangToggle()),
        ],
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: t.canvas,
        border: Border(right: BorderSide(color: t.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const GovWordmark(fontSize: 20),
          const SizedBox(height: 18),
          Text(AppLocalizations.of(context)!.brandHead,
              style: TextStyle(color: t.ink, fontSize: 28, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -0.5)),
          const SizedBox(height: 10),
          Container(height: 3, width: 48, decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          Text(AppLocalizations.of(context)!.brandSub,
              style: TextStyle(color: t.ink2, fontSize: 13.5, height: 1.55)),
          const SizedBox(height: 22),
          _TrustRow(icon: Icons.verified_user_outlined, text: AppLocalizations.of(context)!.trust1),
          _TrustRow(icon: Icons.picture_as_pdf_outlined, text: AppLocalizations.of(context)!.trust2),
          _TrustRow(icon: Icons.phonelink_lock_outlined, text: AppLocalizations.of(context)!.trust3),
        ],
      ),
    );
  }
}

class _TrustRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _TrustRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(6)),
            child: Icon(icon, size: 17, color: t.accentDeep),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: t.ink2, fontSize: 12.5, height: 1.4))),
        ],
      ),
    );
  }
}

class _BrandHeaderCompact extends StatelessWidget {
  const _BrandHeaderCompact();

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(GovSpace.radiusLg),
      ),
      child: Column(
        children: [
          const GovWordmark(fontSize: 18, compact: true),
          const SizedBox(height: 8),
          Text('Government Document Management System', style: TextStyle(color: t.ink3, fontSize: 12.5), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
