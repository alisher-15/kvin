import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import 'staff_shell.dart';

/// Sends (or re-sends) the 6-digit login code to an invited e-mail (Edge Function invite-user).
Future<void> sendLoginCode(String email) async {
  await sb.functions.invoke('invite-user', body: {'email': email.trim().toLowerCase()});
}

bool isEmail(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());

final staffClientsProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  return rows(await sb.from('clients').select().order('company_name'));
});

/// Dispatchers and admins who can be a client's or an order's manager.
final managersProvider = FutureProvider.autoDispose<List<Json>>((ref) async => rows(await rpc('staff_managers')));

/// Picks the client's manager: new orders of this client get them by default,
/// and the driver calls them once the deposit is confirmed.
Future<void> pickClientManager(BuildContext context, WidgetRef ref, Json client) async {
  final l = context.l;
  final managers = await ref.read(managersProvider.future);
  if (!context.mounted) return;
  final picked = await showDialog<({String? id})>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text('${l.manager} · ${client['company_name']}'),
      children: [
        SimpleDialogOption(onPressed: () => Navigator.pop(c, (id: null)), child: Text(l.managerNone)),
        for (final m in managers)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c, (id: m['id'] as String)),
            child: Text('${m['full_name'] ?? ''}${m['phone'] == null ? '' : ' · ${fmtPhone(m['phone'] as String?)}'}'),
          ),
      ],
    ),
  );
  if (picked == null || !context.mounted) return;
  await runAction(context, () async {
    await sb.from('clients').update({'manager_id': picked.id}).eq('id', client['id'] as String);
  }, success: l.saved);
  ref.invalidate(staffClientsProvider);
}

/// A-3: clients are created by the dispatcher; the contact signs in by phone (SMS).
class StaffClientsScreen extends ConsumerWidget {
  const StaffClientsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add_business),
        label: Text(l.newClient),
        onPressed: () async {
          final ok = await showDialog<bool>(context: context, builder: (_) => const _ClientDialog());
          if (ok == true) ref.invalidate(staffClientsProvider);
        },
      ),
      body: StaffPage(
        child: AsyncBody(
          value: ref.watch(staffClientsProvider),
          onRetry: () => ref.invalidate(staffClientsProvider),
          data: (list) => list.isEmpty
              ? EmptyState(l.noData)
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (c, i) {
                    final cl = list[i];
                    final manager = (ref.watch(managersProvider).value ?? const <Json>[])
                        .where((m) => m['id'] == cl['manager_id'])
                        .firstOrNull;
                    return RowTile(
                      leading: Monogram(initials(cl['company_name'] as String?)),
                      title: Text(cl['company_name'] as String),
                      subtitle: Text([
                        if (cl['contact_name'] != null) cl['contact_name'],
                        if (cl['email'] != null) cl['email'],
                        if (cl['phone'] != null) fmtPhone(cl['phone'] as String?),
                        (cl['language'] as String).toUpperCase(),
                        '${l.manager}: ${manager?['full_name'] ?? l.managerNone}',
                      ].join(' · ')),
                      trailing: Wrap(children: [
                        IconButton(
                          tooltip: l.manager,
                          icon: const Icon(Icons.support_agent),
                          onPressed: () => pickClientManager(context, ref, cl),
                        ),
                        if (cl['email'] != null)
                          IconButton(
                            tooltip: l.sendLoginCode,
                            icon: const Icon(Icons.forward_to_inbox),
                            onPressed: () => runAction(context, () => sendLoginCode(cl['email'] as String),
                                success: l.inviteSent(cl['email'] as String)),
                          ),
                        IconButton(
                          tooltip: l.addClientUser,
                          icon: const Icon(Icons.person_add_alt),
                          onPressed: () async {
                            final email = await promptText(context, l.addClientUser,
                                hint: 'name@company.com', keyboard: TextInputType.emailAddress, maxLines: 1);
                            if (email == null || !context.mounted) return;
                            await runAction(context, () async {
                              await rpc('staff_add_client_user', {'p_client': cl['id'], 'p_email': email});
                              await sendLoginCode(email);
                            }, success: l.inviteSent(email));
                          },
                        ),
                      ]),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _ClientDialog extends StatefulWidget {
  const _ClientDialog();

  @override
  State<_ClientDialog> createState() => _ClientDialogState();
}

class _ClientDialogState extends State<_ClientDialog> {
  final _form = GlobalKey<FormState>();
  final _company = TextEditingController();
  final _contact = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  String _lang = 'ru';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      title: Text(l.newClient),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: _company,
              decoration: InputDecoration(labelText: l.companyName),
              validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
            ),
            const SizedBox(height: 10),
            TextFormField(controller: _contact, decoration: InputDecoration(labelText: l.contactName)),
            const SizedBox(height: 10),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: l.emailLabel, helperText: l.staffLoginHint, helperMaxLines: 2),
              validator: (v) => isEmail(v ?? '') ? null : l.errInvalidEmail,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: l.contactPhoneOptional),
              validator: (v) {
                final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                return d.isEmpty || d.length >= 10 ? null : l.errInvalidPhone;
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _lang,
              decoration: InputDecoration(labelText: l.language),
              items: [
                for (final e in LanguageButton.names.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _lang = v ?? 'ru'),
            ),
            const SizedBox(height: 10),
            TextFormField(controller: _notes, decoration: InputDecoration(labelText: l.notes)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: () async {
            if (!_form.currentState!.validate()) return;
            final ok = await runAction(context, () async {
              await rpc('staff_create_client', {
                'p_company': _company.text,
                'p_contact_name': _contact.text,
                'p_email': _email.text,
                'p_phone': _phone.text.trim().isEmpty ? null : _phone.text,
                'p_language': _lang,
                'p_notes': _notes.text,
              });
              await sendLoginCode(_email.text);
            }, success: l.inviteSent(_email.text.trim()));
            if (ok && context.mounted) Navigator.pop(context, true);
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}
