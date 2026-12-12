import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// New password. A driver with the dispatcher's temporary password is sent
/// here by the router and can't leave until the password is changed; anyone
/// else opens it from the profile.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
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
      await sb.auth.updateUser(UserAttributes(password: _password.text));
      await rpc('me_password_changed');
      if (!mounted) return;
      showSnack(context, l.passwordChanged);
      final forced =
          ref.read(profileProvider).value?.mustChangePassword ?? false;
      ref.invalidate(profileProvider);
      if (!forced && context.canPop()) {
        context.pop();
      } else {
        // A forced change came here by redirect, so there is nothing to pop: wait for the profile without the flag,
        // then go home (the router sends '/' to the role's home screen).
        await ref.read(profileProvider.future);
        if (mounted) context.go('/');
      }
    } on AuthException catch (e) {
      // "same_password": the new one must differ from the temporary one.
      if (mounted) {
        setState(
          () => _error = switch (e.code) {
            'weak_password' => l.passwordTooShort,
            'same_password' => l.newPasswordSame,
            _ => errorText(l, e),
          },
        );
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
    final forced =
        ref.watch(profileProvider).value?.mustChangePassword ?? false;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !forced,
        title: Text(forced ? '' : l.changePassword),
        actions: [
          const LanguageButton(),
          if (forced)
            IconButton(
              tooltip: l.logout,
              icon: const Icon(Icons.logout),
              onPressed: () => sb.auth.signOut(),
            ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Kvin.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Kvin.hairline),
              ),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      forced ? l.changeTempPasswordTitle : l.changePassword,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (forced) ...[
                      const SizedBox(height: 8),
                      Text(
                        l.changeTempPasswordText,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Kvin.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      textDirection: TextDirection.ltr,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        labelText: l.newPassword,
                        prefixIcon: const Icon(Icons.lock_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _repeat,
                      obscureText: true,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: l.passwordRepeat,
                        prefixIcon: const Icon(Icons.lock_outline),
                      ),
                      onSubmitted: (_) => _save(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _busy ? null : _save,
                      child: _busy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Kvin.onGold,
                              ),
                            )
                          : Text(l.save),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
