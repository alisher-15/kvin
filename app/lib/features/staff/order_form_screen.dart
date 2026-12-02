import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import 'staff_shell.dart';

final refDataProvider = FutureProvider.autoDispose<Json>((ref) async {
  final res = await Future.wait([
    sb.from('clients').select('id, company_name').order('company_name'),
    sb.from('locations').select().eq('active', true).order('country_code'),
  ]);
  return {'clients': rows(res[0]), 'locations': rows(res[1])};
});

/// A-4: create / edit an order (draft). Status changes go through RPC buttons on the order screen.
class StaffOrderFormScreen extends ConsumerStatefulWidget {
  const StaffOrderFormScreen({super.key, this.orderId});
  final String? orderId;

  @override
  ConsumerState<StaffOrderFormScreen> createState() => _StaffOrderFormScreenState();
}

class _StaffOrderFormScreenState extends ConsumerState<StaffOrderFormScreen> {
  final _form = GlobalKey<FormState>();
  String? _client, _origin, _destination;
  DateTime? _loading;
  final _rate = TextEditingController();
  final _deposit = TextEditingController();
  final _transit = TextEditingController();
  final _notes = TextEditingController();
  String _status = 'draft';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.orderId == null) {
      final settings = await ref.read(settingsProvider.future);
      _deposit.text = '${settings['deposit_default'] ?? 5000}';
      setState(() => _loaded = true);
      return;
    }
    // Money columns are not readable from the table itself (B-4): staff reads them through v_orders.
    final o = await sb.from('v_orders').select().eq('id', widget.orderId!).single();
    setState(() {
      _client = o['client_id'] as String;
      _origin = o['origin_id'] as String;
      _destination = o['destination_id'] as String;
      _loading = parseTs(o['loading_at']);
      _rate.text = '${o['rate_per_car']}';
      _deposit.text = '${o['deposit_amount']}';
      _transit.text = ((o['transit_countries'] as List?) ?? const []).join(', ');
      _notes.text = (o['notes'] as String?) ?? '';
      _status = o['status'] as String;
      _loaded = true;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      initialDate: _loading ?? now.add(const Duration(days: 5)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
    setState(() => _loading = DateTime(d.year, d.month, d.day, t?.hour ?? 9, t?.minute ?? 0));
  }

  Future<void> _save() async {
    final l = context.l;
    if (!_form.currentState!.validate() || _loading == null) {
      showSnack(context, l.errValidation, error: true);
      return;
    }
    final data = <String, dynamic>{
      'client_id': _client,
      'origin_id': _origin,
      'destination_id': _destination,
      'rate_per_car': num.tryParse(_rate.text.replaceAll(' ', '')) ?? 0,
      'transit_countries': [
        for (final c in _transit.text.split(RegExp(r'[,\s]+'))) if (c.trim().length == 2) c.trim().toUpperCase()
      ],
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    };
    if (_status == 'draft') {
      data['loading_at'] = _loading!.toUtc().toIso8601String();
      data['deposit_amount'] = num.tryParse(_deposit.text.replaceAll(' ', '')) ?? 0;
    }
    String? id = widget.orderId;
    final ok = await runAction(context, () async {
      if (id == null) {
        final row = await sb.from('orders').insert(data).select('id').single();
        id = row['id'] as String;
      } else {
        await sb.from('orders').update(data).eq('id', id!);
      }
    }, success: l.saved);
    if (ok && mounted) context.go('/staff/orders/$id');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final refData = ref.watch(refDataProvider);
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final locked = _status != 'draft';
    return AsyncBody(
      value: refData,
      data: (d) {
        final clients = d['clients'] as List<Json>;
        final locations = d['locations'] as List<Json>;
        DropdownMenuItem<String> locItem(Json loc) => DropdownMenuItem(
              value: loc['id'] as String,
              child: Text('${locName(loc['name'], lang)} (${loc['country_code']})'),
            );
        return StaffPage(
          maxWidth: 720,
          child: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(widget.orderId == null ? l.newOrder : l.edit, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _client,
                decoration: InputDecoration(labelText: l.client),
                items: [
                  for (final c in clients)
                    DropdownMenuItem(value: c['id'] as String, child: Text(c['company_name'] as String)),
                ],
                onChanged: locked ? null : (v) => setState(() => _client = v),
                validator: (v) => v == null ? l.required : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _origin,
                decoration: InputDecoration(labelText: l.origin),
                items: [for (final loc in locations) locItem(loc)],
                onChanged: (v) => setState(() => _origin = v),
                validator: (v) => v == null ? l.required : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _destination,
                decoration: InputDecoration(labelText: l.destination),
                items: [for (final loc in locations) locItem(loc)],
                onChanged: (v) => setState(() => _destination = v),
                validator: (v) => v == null ? l.required : (v == _origin ? l.errValidation : null),
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _transit, decoration: InputDecoration(labelText: l.transitCountries)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text('${l.loadingDate}: ${fmtDateTime(_loading, lang)}'),
                onPressed: locked ? null : _pickDate,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _rate,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: '${l.ratePerCar}, ₸'),
                validator: (v) => num.tryParse((v ?? '').replaceAll(' ', '')) == null ? l.required : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _deposit,
                enabled: !locked,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: '${l.deposit}, ₸'),
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _notes, maxLines: 3, decoration: InputDecoration(labelText: l.notes)),
              if (locked) Padding(padding: const EdgeInsets.only(top: 8), child: Text(l.errOrderLockedFields)),
              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => context.pop(), child: Text(l.cancel)),
                const SizedBox(width: 8),
                FilledButton(onPressed: _save, child: Text(l.save)),
              ]),
            ]),
          ),
        );
      },
    );
  }
}
