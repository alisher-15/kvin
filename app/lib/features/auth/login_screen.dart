import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Sign-in by role (docs/GRILL_REVIEW.md):
///   Driver — phone + SMS code (self sign-up).
///   Client / staff — e-mail + password; accounts are created by the dispatcher,
///   the first password is set with a code from the e-mail ("First login").
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  // Drivers use the phone app; clients and dispatchers mostly the web.
  late final _tabs = TabController(length: 2, vsync: this, initialIndex: kIsWeb ? 1 : 0)
    ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(actions: const [LanguageButton()], shape: const Border()),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Center(child: KvinLogo(size: 128)),
              const SizedBox(height: 20),
              Text(
                l.appTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: Kvin.goldLight,
                  letterSpacing: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(l.loginSubtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: Kvin.textSecondary)),
              const SizedBox(height: 28),
              Container(
                decoration: BoxDecoration(
                  color: Kvin.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Kvin.hairline),
                ),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TabBar(
                    controller: _tabs,
                    indicatorSize: TabBarIndicatorSize.tab,
                    tabs: [
                      for (final t in [l.roleDriver, l.tabStaffLogin])
                        Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1))),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Height follows the form: no clipped errors, Persian or large text.
                  AnimatedSize(
                    duration: Kvin.medium,
                    curve: Kvin.easeOut,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: Kvin.fast,
                      switchInCurve: Kvin.easeOut,
                      switchOutCurve: Kvin.easeOut,
                      child: _tabs.index == 0
                          ? const _DriverLogin(key: ValueKey('driver'))
                          : const _EmailLogin(key: ValueKey('email')),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DriverLogin extends StatefulWidget {
  const _DriverLogin({super.key});

  @override
  State<_DriverLogin> createState() => _DriverLoginState();
}

class _DriverLoginState extends State<_DriverLogin> {
  final _phone = TextEditingController(text: '+7');
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  String get _normalized => '+${_phone.text.replaceAll(RegExp(r'\D'), '')}';

  Future<void> _send() async {
    final digits = _normalized.substring(1);
    // +7 (KZ/RU): exactly 11 digits, otherwise a typo silently creates a new account
    if (digits.length < 10 || digits.length > 15 || (digits.startsWith('7') && digits.length != 11)) {
      setState(() => _error = context.l.errInvalidPhone);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sb.auth.signInWithOtp(phone: _normalized);
      setState(() => _codeSent = true);
    } catch (e) {
      setState(() => _error = errorText(context.l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sb.auth.verifyOTP(type: OtpType.sms, phone: _normalized, token: _code.text.trim());
      // Router redirect takes over once the session and profile are available.
    } catch (e) {
      if (mounted) setState(() => _error = e is AuthException ? context.l.invalidCode : errorText(context.l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _phone,
        enabled: !_codeSent && !_busy,
        keyboardType: TextInputType.phone,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(labelText: l.phoneLabel, prefixIcon: const Icon(Icons.phone)),
        onSubmitted: (_) => _send(),
      ),
      if (_codeSent) ...[
        const SizedBox(height: 8),
        Text(l.codeSentTo(_normalized), style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        TextField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textDirection: TextDirection.ltr,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: l.codeLabel, prefixIcon: const Icon(Icons.lock_outline)),
          onSubmitted: (_) => _verify(),
        ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
      ],
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy ? null : (_codeSent ? _verify : _send),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        child: Padding(
          padding: EdgeInsets.zero,
          child: _busy
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Kvin.onGold))
              : Text(_codeSent ? l.signIn : l.sendCode),
        ),
      ),
      if (_codeSent)
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton(
            onPressed: _busy ? null : () => setState(() => _codeSent = false),
            child: Text(l.changePhone),
          ),
          TextButton(onPressed: _busy ? null : _send, child: Text(l.resendCode)),
        ]),
    ]);
  }
}

class _EmailLogin extends StatefulWidget {
  const _EmailLogin({super.key});

  @override
  State<_EmailLogin> createState() => _EmailLoginState();
}

class _EmailLoginState extends State<_EmailLogin> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sb.auth.signInWithPassword(email: _email.text.trim().toLowerCase(), password: _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final theme = Theme.of(context);
    return AutofillGroup(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          autofillHints: const [AutofillHints.email, AutofillHints.username],
          decoration: InputDecoration(labelText: l.emailLabel, prefixIcon: const Icon(Icons.alternate_email)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: true,
          textDirection: TextDirection.ltr,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(labelText: l.passwordLabel, prefixIcon: const Icon(Icons.lock_outline)),
          onSubmitted: (_) => _signIn(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _signIn,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Padding(
            padding: EdgeInsets.zero,
            child: _busy
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Kvin.onGold))
                : Text(l.signIn),
          ),
        ),
        TextButton(
          onPressed: () => context.push('/login/code', extra: _email.text.trim()),
          child: Text(l.firstLoginOrForgot),
        ),
        const SizedBox(height: 8),
        Text(l.staffLoginHint, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
      ]),
    );
  }
}
