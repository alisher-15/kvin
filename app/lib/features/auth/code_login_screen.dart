import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// First login of an invited client / staff member, and "forgot password":
/// e-mail -> 6-digit code from the e-mail + new password.
class CodeLoginScreen extends StatefulWidget {
  const CodeLoginScreen({super.key, this.initialEmail});
  final String? initialEmail;

  @override
  State<CodeLoginScreen> createState() => _CodeLoginScreenState();
}

class _CodeLoginScreenState extends State<CodeLoginScreen> {
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String? _error;

  String get _normalized => _email.text.trim().toLowerCase();

  Future<void> _sendCode() async {
    final l = context.l;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_normalized)) {
      setState(() => _error = l.errInvalidEmail);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // The "recovery" e-mail template contains the 6-digit code (supabase/templates/login_code.html).
      await sb.auth.resetPasswordForEmail(_normalized);
      setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final l = context.l;
    if (_password.text.length < 8) {
      setState(() => _error = l.passwordTooShort);
      return;
    }
    if (_password.text != _repeat.text) {
      setState(() => _error = l.passwordsMismatch);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sb.auth.verifyOTP(type: OtpType.recovery, email: _normalized, token: _code.text.trim());
      // Signed in now; set the password right away (the router then opens the home screen).
      await sb.auth.updateUser(UserAttributes(password: _password.text));
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.code == 'weak_password' ? l.passwordTooShort : l.invalidCode);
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
    return Scaffold(
      appBar: AppBar(actions: const [LanguageButton()]),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Center(child: KvinLogo(size: 96)),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Kvin.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Kvin.hairline),
                ),
                child: AnimatedSize(
                  duration: Kvin.medium,
                  curve: Kvin.easeOut,
                  alignment: Alignment.topCenter,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l.firstLoginOrForgot, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              TextField(
                controller: _email,
                enabled: !_sent && !_busy,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: l.emailLabel, prefixIcon: const Icon(Icons.alternate_email)),
                onSubmitted: (_) => _sendCode(),
              ),
              if (_sent) ...[
                const SizedBox(height: 8),
                Text(l.codeSentEmail(_normalized), style: theme.textTheme.bodySmall),
                const SizedBox(height: 12),
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: l.codeFromEmail, prefixIcon: const Icon(Icons.pin_outlined)),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: _password,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: InputDecoration(labelText: l.newPassword, prefixIcon: const Icon(Icons.lock_outline)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _repeat,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: l.passwordRepeat, prefixIcon: const Icon(Icons.lock_outline)),
                  onSubmitted: (_) => _confirm(),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _busy ? null : (_sent ? _confirm : _sendCode),
                child: _busy
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Kvin.onGold))
                    : Text(_sent ? l.setPasswordAndLogin : l.sendCodeEmail),
              ),
              if (_sent)
                TextButton(onPressed: _busy ? null : _sendCode, child: Text(l.resendCode)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
