import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Driver accounts are made by staff (Edge Function driver-account): login is
/// the phone, the first password is temporary and shown once.
Future<Json> _call(Json body) async {
  final res = await sb.functions.invoke('driver-account', body: body);
  return Map<String, dynamic>.from(res.data as Map);
}

/// "Add driver": name + phone, then the login and temporary password.
/// Returns true when an account was created.
Future<bool> showAddDriverDialog(BuildContext context) async {
  final res = await showDialog<Json>(
    context: context,
    builder: (_) => const _AddDriverDialog(),
  );
  if (res == null || !context.mounted) return false;
  await showCredentialsDialog(context, context.l.driverAccountCreated, res);
  return true;
}

/// "Reset password": the old password stops working, all sessions end.
Future<bool> resetDriverPassword(BuildContext context, String driverId) async {
  final l = context.l;
  if (!await confirmDialog(
    context,
    l.resetPassword,
    text: l.resetPasswordConfirm,
    okLabel: l.resetPassword,
    danger: true,
  )) {
    return false;
  }
  if (!context.mounted) return false;
  Json? res;
  final ok = await runAction(context, () async {
    res = await _call({'action': 'reset_password', 'driver_id': driverId});
  });
  if (!ok || res == null || !context.mounted) return false;
  await showCredentialsDialog(context, l.driverPasswordReset, res!);
  return true;
}

Future<void> showCredentialsDialog(
  BuildContext context,
  String title,
  Json res,
) {
  final l = context.l;
  final login = fmtPhone(res['login'] as String?).replaceAll('‎', '');
  final password = res['password'] as String? ?? '';
  final t = Theme.of(context).textTheme;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.driverCredentialsText,
              style: t.bodyMedium?.copyWith(color: Kvin.textSecondary),
            ),
            const SizedBox(height: 16),
            InfoRow(l.loginLabel, login),
            InfoRow(l.tempPassword, password),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          icon: const Icon(Icons.copy),
          label: Text(l.copyLoginPassword),
          onPressed: () {
            Clipboard.setData(
              ClipboardData(text: l.credentialsCopyText(login, password)),
            );
            showSnack(c, l.copied);
          },
        ),
        FilledButton(onPressed: () => Navigator.pop(c), child: Text(l.done)),
      ],
    ),
  );
}

class _AddDriverDialog extends StatefulWidget {
  const _AddDriverDialog();

  @override
  State<_AddDriverDialog> createState() => _AddDriverDialogState();
}

class _AddDriverDialogState extends State<_AddDriverDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController(text: '+7 ');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await _call({
        'action': 'create',
        'phone': phoneDigits(_phone.text),
        'full_name': _name.text.trim(),
      });
      if (mounted) Navigator.pop(context, res);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context.l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      title: Text(l.addDriver),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: l.fullName),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? l.required : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                inputFormatters: const [PhoneInputFormatter()],
                decoration: InputDecoration(labelText: l.phoneLabel),
                validator: (v) => isValidPhoneDigits(phoneDigits(v ?? ''))
                    ? null
                    : l.errInvalidPhone,
                onFieldSubmitted: (_) => _create(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _create,
          child: _busy
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Kvin.onGold,
                  ),
                )
              : Text(l.addDriver),
        ),
      ],
    );
  }
}
