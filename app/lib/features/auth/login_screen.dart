import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Sign-in by role (docs/GRILL_REVIEW.md):
///   Driver — phone + password; the account is created by the dispatcher
///   (Edge Function driver-account), the first password is temporary.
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

/// Phone + password. The account and the first password come from the
/// dispatcher (Edge Function driver-account); no SMS, no self sign-up.
class _DriverLoginState extends State<_DriverLogin> {
  final _phone = TextEditingController(text: '+7 ');
  final _password = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final l = context.l;
    final digits = phoneDigits(_phone.text);
    if (!isValidPhoneDigits(digits)) {
      setState(() => _error = l.errInvalidPhone);
      return;
    }
    if (_password.text.isEmpty) {
      setState(() => _error = l.invalidPhoneOrPassword);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sb.auth.signInWithPassword(email: Config.driverLoginEmail(digits), password: _password.text);
      // Router redirect takes over once the session and profile are available.
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _error = switch (e) {
              _ when e.code == 'user_banned' => l.blockedText,
              _ when isNetworkError(e) => l.errNetwork,
              _ => l.invalidPhoneOrPassword,
            });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(l, e));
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
          controller: _phone,
          enabled: !_busy,
          keyboardType: TextInputType.phone,
          inputFormatters: const [PhoneInputFormatter()],
          textDirection: TextDirection.ltr,
          autofillHints: const [AutofillHints.telephoneNumber, AutofillHints.username],
          decoration: InputDecoration(labelText: l.phoneLabel, prefixIcon: const Icon(Icons.phone)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          enabled: !_busy,
          obscureText: _hide,
          textDirection: TextDirection.ltr,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: l.passwordLabel,
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _hide = !_hide),
            ),
          ),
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
          child: _busy
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Kvin.onGold))
              : Text(l.signIn),
        ),
        const SizedBox(height: 12),
        Text(l.driverLoginHint, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
      ]),
    );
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
