import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import 'clients_screen.dart';
import 'staff_shell.dart';
import 'staff_tones.dart' show settingOn;

final docTypesAdminProvider = FutureProvider.autoDispose<List<Json>>(
    (ref) async => rows(await sb.from('document_types').select().order('sort', ascending: true)));
final locationsAdminProvider = FutureProvider.autoDispose<List<Json>>(
    (ref) async => rows(await sb.from('locations').select().order('country_code')));
final staffUsersProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  final users = rows(await sb.from('profiles').select().inFilter('role', ['dispatcher', 'admin']).order('full_name'));
  final invites = rows(await sb.from('invitations').select().inFilter('role', ['dispatcher', 'admin']).isFilter('accepted_at', null));
  return [...users, for (final i in invites) {...i, 'invited': true}];
});

/// S-1..S-4: settings, body types, document types, locations, staff.
class StaffAdminScreen extends StatelessWidget {
  const StaffAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return DefaultTabController(
      length: 5,
      child: Column(children: [
        TabBar(isScrollable: true, tabs: [
          Tab(text: l.settings),
          Tab(text: l.bodyTypes),
          Tab(text: l.documentTypes),
          Tab(text: l.locations),
          Tab(text: l.staffUsers),
        ]),
        const Expanded(
            child: TabBarView(children: [_SettingsTab(), _BodyTypesTab(), _DocTypesTab(), _LocationsTab(), _StaffTab()])),
      ]),
    );
  }
}

// ------------------------------------------------------------------ settings
class _SettingsTab extends ConsumerStatefulWidget {
  const _SettingsTab();

  @override
  ConsumerState<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends ConsumerState<_SettingsTab> {
  final _c = <String, TextEditingController>{};
  bool _init = false;
  bool _prices = true;
  bool _firstCome = true;
  bool _loadingLock = false;
  bool _borderAuto = true;
  bool _eta = false;

  /// Tracking settings (T-2, T-5, K-5) with their defaults when the row is missing.
  /// `alert_no_gps_hours` is in hours (shared with the review-fixes branch); `trip_eta_enabled` is numeric 0/1.
  static const _tracking = {'eta_avg_kmh': 45, 'eta_border_default_hours': 6, 'alert_no_gps_hours': 2};

  static const _numeric = ['deposit_default', 'free_cancel_hours', 'hold_minutes', 'reserve_offer_hours', 'video_retention_months',
    'waybill_photos_max'];

  TextEditingController c(String k) => _c.putIfAbsent(k, TextEditingController.new);

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final labels = {
      'deposit_default': l.settingDeposit,
      'free_cancel_hours': l.settingFreeCancel,
      'hold_minutes': l.settingHold,
      'reserve_offer_hours': l.settingReserve,
      'video_retention_months': l.settingRetention,
      'waybill_photos_max': l.settingWaybillMax,
    };
    return AsyncBody(
      value: ref.watch(settingsProvider),
      data: (s) {
        if (!_init) {
          for (final k in _numeric) {
            c(k).text = '${s[k] ?? ''}';
          }
          c('dispatcher_phone').text = '${s['dispatcher_phone'] ?? ''}';
          _prices = s['prices_enabled'] != false;
          _firstCome = isFirstCome(s);
          _loadingLock = s['loading_time_lock'] == true;
          _borderAuto = s['border_autodetect'] != false;
          _eta = settingOn(s['trip_eta_enabled']);
          for (final e in _tracking.entries) {
            c(e.key).text = '${s[e.key] ?? e.value}';
          }
          final pay = (s['payment_details'] as Map?) ?? const {};
          for (final lang in ['ru', 'kk', 'en', 'fa']) {
            c('pay_$lang').text = '${pay[lang] ?? ''}';
          }
          _init = true;
        }
        return StaffPage(
          maxWidth: 720,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            // ❓ the customer may not want any amounts in the system (BR-43)
            Card(
              child: SwitchListTile(
                secondary: const Icon(Icons.payments_outlined),
                title: Text(l.pricesEnabled),
                subtitle: Text(l.pricesEnabledHint),
                value: _prices,
                onChanged: (v) => setState(() => _prices = v),
              ),
            ),
            const SizedBox(height: 12),
            // The customer's scenario (Dec 2026): the first driver to take an order carries it.
            Card(
              child: SwitchListTile(
                secondary: const Icon(Icons.bolt),
                title: Text(l.orderMode),
                subtitle: Text(_firstCome ? l.orderModeFirstCome : l.orderModeQueue),
                value: _firstCome,
                onChanged: (v) => setState(() => _firstCome = v),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile(
                secondary: const Icon(Icons.schedule),
                title: Text(l.loadingTimeLock),
                value: _loadingLock,
                onChanged: (v) => setState(() => _loadingLock = v),
              ),
            ),
            const SizedBox(height: 12),
            for (final k in _numeric) ...[
              TextField(controller: c(k), keyboardType: TextInputType.number, decoration: InputDecoration(labelText: labels[k])),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            Text(l.trackingSettings, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(children: [
                SwitchListTile(
                  secondary: const Icon(Icons.flag_outlined),
                  title: Text(l.settingBorderAutodetect),
                  subtitle: Text(l.settingBorderAutodetectHint),
                  value: _borderAuto,
                  onChanged: (v) => setState(() => _borderAuto = v),
                ),
                const Divider(height: 1),
                // ❓ outside the TZ (section 12): off by default, the customer decides.
                SwitchListTile(
                  secondary: const Icon(Icons.schedule_send_outlined),
                  title: Text(l.settingEtaEnabled),
                  subtitle: Text(l.settingEtaEnabledHint),
                  value: _eta,
                  onChanged: (v) => setState(() => _eta = v),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.share_location_outlined),
                  title: Text(l.checkpointsDirectory),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/staff/admin/checkpoints'),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            for (final (k, label) in [
              ('alert_no_gps_hours', l.settingNoGpsHours),
              if (_eta) ('eta_avg_kmh', l.settingEtaKmh),
              if (_eta) ('eta_border_default_hours', l.settingEtaBorderHours),
            ]) ...[
              TextField(controller: c(k), keyboardType: TextInputType.number, decoration: InputDecoration(labelText: label)),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: c('dispatcher_phone'),
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: l.settingDispatcherPhone),
            ),
            const SizedBox(height: 16),
            Text(l.settingPayment, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final lang in ['ru', 'kk', 'en', 'fa']) ...[
              TextField(
                controller: c('pay_$lang'),
                maxLines: 2,
                decoration: InputDecoration(labelText: '${l.settingPayment} (${lang.toUpperCase()})'),
              ),
              const SizedBox(height: 10),
            ],
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: () async {
                  await runAction(context, () async {
                    final upserts = <Json>[
                      {'key': 'prices_enabled', 'value': _prices},
                      {'key': 'order_mode', 'value': _firstCome ? 'first_come' : 'queue'},
                      {'key': 'loading_time_lock', 'value': _loadingLock},
                      {'key': 'border_autodetect', 'value': _borderAuto},
                      {'key': 'trip_eta_enabled', 'value': _eta ? 1 : 0},
                      for (final k in _tracking.keys)
                        if (num.tryParse(c(k).text.trim().replaceAll(',', '.')) case final v? when v > 0)
                          {'key': k, 'value': v},
                      for (final k in _numeric)
                        if (num.tryParse(c(k).text.trim()) != null) {'key': k, 'value': num.parse(c(k).text.trim())},
                      {'key': 'dispatcher_phone', 'value': c('dispatcher_phone').text.replaceAll(RegExp(r'\D'), '')},
                      {
                        'key': 'payment_details',
                        'value': {for (final lang in ['ru', 'kk', 'en', 'fa']) lang: c('pay_$lang').text.trim()},
                      },
                    ];
                    await sb.from('settings').upsert(upserts);
                  }, success: l.saved);
                  ref.invalidate(settingsProvider);
                },
                child: Text(l.save),
              ),
            ),
          ]),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ document types (BR-2)
class _DocTypesTab extends ConsumerWidget {
  const _DocTypesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          if (await showDialog<bool>(context: context, builder: (_) => const _DocTypeDialog()) == true) {
            ref.invalidate(docTypesAdminProvider);
          }
        },
        child: const Icon(Icons.add),
      ),
      body: AsyncBody(
        value: ref.watch(docTypesAdminProvider),
        data: (list) => ListView(padding: const EdgeInsets.only(bottom: 80), children: [
          for (final t in list)
            ListTile(
              leading: Icon(t['applies_to'] == 'truck' ? Icons.local_shipping_outlined : Icons.person_outline),
              title: Text(locName(t['name'], context.lang)),
              subtitle: Text([
                t['applies_to'] == 'truck' ? l.stepTruck : l.driver,
                if (t['required'] == true) l.requiredDoc,
                if (t['has_expiry'] == true) l.hasExpiry,
                if (t['for_dangerous'] == true) l.forDangerous,
                if (((t['body_type_ids'] as List?) ?? const []).isNotEmpty)
                  bodyNames(ref.watch(bodyTypesProvider).value ?? const [], t['body_type_ids'] as List?, context.lang, l),
                '${l.pages}: ${t['pages']}',
                if (t['active'] != true) l.blocked,
              ].join(' · ')),
              trailing: const Icon(Icons.edit),
              onTap: () async {
                if (await showDialog<bool>(context: context, builder: (_) => _DocTypeDialog(row: t)) == true) {
                  ref.invalidate(docTypesAdminProvider);
                }
              },
            ),
        ]),
      ),
    );
  }
}

class _DocTypeDialog extends ConsumerStatefulWidget {
  const _DocTypeDialog({this.row});
  final Json? row;

  @override
  ConsumerState<_DocTypeDialog> createState() => _DocTypeDialogState();
}

class _DocTypeDialogState extends ConsumerState<_DocTypeDialog> {
  late bool _dangerous = widget.row?['for_dangerous'] as bool? ?? false;
  late final _bodies = <String>{...((widget.row?['body_type_ids'] as List?) ?? const []).cast<String>()};
  late final _names = {
    for (final lang in ['ru', 'kk', 'en', 'fa'])
      lang: TextEditingController(text: (widget.row?['name'] as Map?)?[lang] as String? ?? ''),
  };
  late final _pages = TextEditingController(text: '${widget.row?['pages'] ?? 1}');
  late final _sort = TextEditingController(text: '${widget.row?['sort'] ?? 100}');
  late String _applies = widget.row?['applies_to'] as String? ?? 'driver';
  late bool _required = widget.row?['required'] as bool? ?? true;
  late bool _expiry = widget.row?['has_expiry'] as bool? ?? false;
  late bool _active = widget.row?['active'] as bool? ?? true;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final labels = {'ru': l.nameRu, 'kk': l.nameKk, 'en': l.nameEn, 'fa': l.nameFa};
    return AlertDialog(
      title: Text(l.documentTypes),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final e in _names.entries) ...[
              TextField(controller: e.value, decoration: InputDecoration(labelText: labels[e.key])),
              const SizedBox(height: 8),
            ],
            DropdownButtonFormField<String>(
              initialValue: _applies,
              decoration: InputDecoration(labelText: l.appliesTo),
              items: [
                DropdownMenuItem(value: 'driver', child: Text(l.driver)),
                DropdownMenuItem(value: 'truck', child: Text(l.stepTruck)),
              ],
              onChanged: (v) => setState(() => _applies = v ?? 'driver'),
            ),
            SwitchListTile(value: _required, title: Text(l.requiredDoc), onChanged: (v) => setState(() => _required = v)),
            SwitchListTile(value: _expiry, title: Text(l.hasExpiry), onChanged: (v) => setState(() => _expiry = v)),
            SwitchListTile(value: _active, title: Text(l.status), onChanged: (v) => setState(() => _active = v)),
            SwitchListTile(
                value: _dangerous, title: Text(l.forDangerous), onChanged: (v) => setState(() => _dangerous = v)),
            Align(alignment: AlignmentDirectional.centerStart, child: Text(l.forBodies)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final b in ref.watch(bodyTypesProvider).value ?? const <Json>[])
                FilterChip(
                  label: Text(locName(b['name'], context.lang)),
                  selected: _bodies.contains(b['id']),
                  onSelected: (on) => setState(() => on ? _bodies.add(b['id'] as String) : _bodies.remove(b['id'])),
                ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: _pages, decoration: InputDecoration(labelText: l.pages))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _sort, decoration: const InputDecoration(labelText: 'Sort'))),
            ]),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: () async {
            if (_names['ru']!.text.trim().isEmpty) {
              showSnack(context, l.required, error: true);
              return;
            }
            final data = {
              'name': {for (final e in _names.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()},
              'applies_to': _applies,
              'required': _required,
              'has_expiry': _expiry,
              'active': _active,
              'pages': int.tryParse(_pages.text) ?? 1,
              'sort': int.tryParse(_sort.text) ?? 100,
              'for_dangerous': _dangerous,
              'body_type_ids': _bodies.toList(),
            };
            final ok = await runAction(context, () async {
              if (widget.row == null) {
                await sb.from('document_types').insert({...data, 'code': 'doc_${DateTime.now().millisecondsSinceEpoch}'});
              } else {
                await sb.from('document_types').update(data).eq('id', widget.row!['id'] as String);
              }
            }, success: l.saved);
            if (ok && context.mounted) Navigator.pop(context, true);
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ body types (BR-37)
class _BodyTypesTab extends ConsumerWidget {
  const _BodyTypesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    Future<void> open([Json? row]) async {
      if (await showDialog<bool>(context: context, builder: (_) => _BodyTypeDialog(row: row)) == true) {
        ref.invalidate(bodyTypesProvider);
      }
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: open, child: const Icon(Icons.add)),
      body: AsyncBody(
        value: ref.watch(bodyTypesProvider),
        data: (list) => ListView(padding: const EdgeInsets.only(bottom: 80), children: [
          for (final b in list)
            ListTile(
              leading: Icon(b['temperature'] == true ? Icons.ac_unit : Icons.local_shipping_outlined),
              title: Text(locName(b['name'], context.lang)),
              subtitle: Text([
                b['code'],
                [for (final u in (b['units'] as List? ?? const [])) unitLongLabel(l, u as String)].join(', '),
                if (b['temperature'] == true) l.temperatureBody,
                if (b['active'] != true) l.blocked,
              ].join(' · ')),
              trailing: const Icon(Icons.edit),
              onTap: () => open(b),
            ),
        ]),
      ),
    );
  }
}

class _BodyTypeDialog extends StatefulWidget {
  const _BodyTypeDialog({this.row});
  final Json? row;

  @override
  State<_BodyTypeDialog> createState() => _BodyTypeDialogState();
}

class _BodyTypeDialogState extends State<_BodyTypeDialog> {
  late final _names = {
    for (final lang in ['ru', 'kk', 'en', 'fa'])
      lang: TextEditingController(text: (widget.row?['name'] as Map?)?[lang] as String? ?? ''),
  };
  late final _code = TextEditingController(text: widget.row?['code'] as String? ?? '');
  late final _sort = TextEditingController(text: '${widget.row?['sort'] ?? 100}');
  late final _units = <String>{...((widget.row?['units'] as List?) ?? const ['t']).cast<String>()};
  late bool _temperature = widget.row?['temperature'] as bool? ?? false;
  late bool _active = widget.row?['active'] as bool? ?? true;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final labels = {'ru': l.nameRu, 'kk': l.nameKk, 'en': l.nameEn, 'fa': l.nameFa};
    return AlertDialog(
      title: Text(l.bodyType),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final e in _names.entries) ...[
              TextField(controller: e.value, decoration: InputDecoration(labelText: labels[e.key])),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _code,
              enabled: widget.row == null,
              decoration: InputDecoration(labelText: '${l.code} (a-z, 0-9, _)'),
            ),
            const SizedBox(height: 12),
            Text(l.capacitiesToFill),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              for (final u in const ['car', 't', 'm3', 'pallet'])
                FilterChip(
                  label: Text(u == 'car' ? l.cargoKindCars : unitLongLabel(l, u)),
                  selected: _units.contains(u),
                  onSelected: (on) => setState(() => on ? _units.add(u) : _units.remove(u)),
                ),
            ]),
            SwitchListTile(
                value: _temperature, title: Text(l.temperatureBody), onChanged: (v) => setState(() => _temperature = v)),
            SwitchListTile(value: _active, title: Text(l.status), onChanged: (v) => setState(() => _active = v)),
            TextField(controller: _sort, decoration: const InputDecoration(labelText: 'Sort')),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: () async {
            final code = _code.text.trim().toLowerCase();
            if (_names['ru']!.text.trim().isEmpty || !RegExp(r'^[a-z0-9_]+$').hasMatch(code)) {
              showSnack(context, l.errValidation, error: true);
              return;
            }
            final data = {
              'name': {for (final e in _names.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()},
              'units': _units.toList(),
              'temperature': _temperature,
              'active': _active,
              'sort': int.tryParse(_sort.text) ?? 100,
            };
            final ok = await runAction(context, () async {
              if (widget.row == null) {
                await sb.from('body_types').insert({...data, 'code': code});
              } else {
                await sb.from('body_types').update(data).eq('id', widget.row!['id'] as String);
              }
            }, success: l.saved);
            if (ok && context.mounted) Navigator.pop(context, true);
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ locations (S-3)
class _LocationsTab extends ConsumerWidget {
  const _LocationsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          if (await showDialog<bool>(context: context, builder: (_) => const _LocationDialog()) == true) {
            ref.invalidate(locationsAdminProvider);
          }
        },
        child: const Icon(Icons.add_location_alt),
      ),
      body: AsyncBody(
        value: ref.watch(locationsAdminProvider),
        data: (list) => ListView(padding: const EdgeInsets.only(bottom: 80), children: [
          for (final loc in list)
            ListTile(
              leading: CircleAvatar(child: Text(loc['country_code'] as String)),
              title: Text(locName(loc['name'], context.lang)),
              subtitle: Text('${loc['lat']}, ${loc['lon']}'),
              trailing: const Icon(Icons.edit),
              onTap: () async {
                if (await showDialog<bool>(context: context, builder: (_) => _LocationDialog(row: loc)) == true) {
                  ref.invalidate(locationsAdminProvider);
                }
              },
            ),
        ]),
      ),
    );
  }
}

class _LocationDialog extends StatefulWidget {
  const _LocationDialog({this.row});
  final Json? row;

  @override
  State<_LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<_LocationDialog> {
  late final _names = {
    for (final lang in ['ru', 'kk', 'en', 'fa'])
      lang: TextEditingController(text: (widget.row?['name'] as Map?)?[lang] as String? ?? ''),
  };
  late final _country = TextEditingController(text: widget.row?['country_code'] as String? ?? 'KZ');
  late final _lat = TextEditingController(text: '${widget.row?['lat'] ?? ''}');
  late final _lon = TextEditingController(text: '${widget.row?['lon'] ?? ''}');

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final labels = {'ru': l.nameRu, 'kk': l.nameKk, 'en': l.nameEn, 'fa': l.nameFa};
    return AlertDialog(
      title: Text(l.locations),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final e in _names.entries) ...[
              TextField(controller: e.value, decoration: InputDecoration(labelText: labels[e.key])),
              const SizedBox(height: 8),
            ],
            TextField(controller: _country, maxLength: 2, decoration: InputDecoration(labelText: l.countryCode)),
            Row(children: [
              Expanded(child: TextField(controller: _lat, decoration: InputDecoration(labelText: l.latitude))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _lon, decoration: InputDecoration(labelText: l.longitude))),
            ]),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: () async {
            final lat = double.tryParse(_lat.text.replaceAll(',', '.'));
            final lon = double.tryParse(_lon.text.replaceAll(',', '.'));
            if (_names['ru']!.text.trim().isEmpty || lat == null || lon == null || _country.text.trim().length != 2) {
              showSnack(context, l.errValidation, error: true);
              return;
            }
            final data = {
              'name': {for (final e in _names.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()},
              'country_code': _country.text.trim().toUpperCase(),
              'lat': lat,
              'lon': lon,
            };
            final ok = await runAction(context, () async {
              if (widget.row == null) {
                await sb.from('locations').insert(data);
              } else {
                await sb.from('locations').update(data).eq('id', widget.row!['id'] as String);
              }
            }, success: l.saved);
            if (ok && context.mounted) Navigator.pop(context, true);
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ staff (S-1)
class _StaffTab extends ConsumerWidget {
  const _StaffTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.person_add),
        label: Text(l.inviteStaff),
        onPressed: () async {
          final email = await promptText(context, l.inviteStaff,
              hint: 'name@company.kz', keyboard: TextInputType.emailAddress, maxLines: 1);
          if (email == null || !context.mounted) return;
          final name = await promptText(context, l.fullName, maxLines: 1, required: false);
          if (!context.mounted) return;
          final role = await showDialog<String>(
            context: context,
            builder: (c) => SimpleDialog(title: Text(l.selectRole), children: [
              SimpleDialogOption(onPressed: () => Navigator.pop(c, 'dispatcher'), child: Text(l.roleDispatcher)),
              SimpleDialogOption(onPressed: () => Navigator.pop(c, 'admin'), child: Text(l.roleAdmin)),
            ]),
          );
          if (role == null || !context.mounted) return;
          await runAction(context, () async {
            await rpc('admin_invite_staff', {'p_email': email, 'p_full_name': name, 'p_role': role});
            await sendLoginCode(email);
          }, success: l.inviteSent(email));
          ref.invalidate(staffUsersProvider);
        },
      ),
      body: AsyncBody(
        value: ref.watch(staffUsersProvider),
        data: (list) => ListView(padding: const EdgeInsets.only(bottom: 80), children: [
          for (final u in list)
            ListTile(
              leading: Icon(u['invited'] == true ? Icons.mail_outline : Icons.person),
              title: Text(u['full_name'] as String? ?? (u['email'] as String? ?? '')),
              subtitle: Text(<String>[
                (u['email'] as String?) ?? '',
                if (u['email'] != null && u['phone'] != null) fmtPhone(u['phone'] as String?),
                if (u['email'] == null) fmtPhone(u['phone'] as String?),
                roleLabel(l, u['role'] as String?),
              ].where((x) => x.isNotEmpty).join(' · ')),
              trailing: u['invited'] == true
                  ? IconButton(
                      tooltip: l.sendLoginCode,
                      icon: const Icon(Icons.forward_to_inbox),
                      onPressed: () => runAction(context, () => sendLoginCode(u['email'] as String),
                          success: l.inviteSent(u['email'] as String)),
                    )
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      // The manager's number that drivers call after the deposit (first come).
                      IconButton(
                        tooltip: l.staffPhone,
                        icon: const Icon(Icons.phone_outlined),
                        onPressed: () async {
                          final phone = await promptText(context, l.staffPhone,
                              initial: u['phone'] as String?, keyboard: TextInputType.phone, maxLines: 1);
                          if (phone == null || !context.mounted) return;
                          await runAction(context, () async => rpc('staff_set_phone', {'p_user': u['id'], 'p_phone': phone}),
                              success: l.saved);
                          ref.invalidate(staffUsersProvider);
                        },
                      ),
                      u['status'] == 'blocked'
                      ? TextButton(
                          onPressed: () async {
                            await runAction(context,
                                () async => rpc('staff_set_user_block', {'p_user': u['id'], 'p_blocked': false}));
                            ref.invalidate(staffUsersProvider);
                          },
                          child: Text(l.unblock))
                      : IconButton(
                          icon: const Icon(Icons.block),
                          tooltip: l.block,
                          onPressed: () async {
                            final reason = await promptText(context, l.block, hint: l.enterReason);
                            if (reason == null || !context.mounted) return;
                            await runAction(context, () async =>
                                rpc('staff_set_user_block', {'p_user': u['id'], 'p_blocked': true, 'p_reason': reason}));
                            ref.invalidate(staffUsersProvider);
                          },
                        ),
                    ]),
            ),
        ]),
      ),
    );
  }
}
