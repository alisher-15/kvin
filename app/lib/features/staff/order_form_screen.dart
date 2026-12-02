import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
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
  // general cargo (BR-39)
  String _kind = 'cars';
  String _unit = 't';
  final _qty = TextEditingController();
  final _cargoName = TextEditingController();
  final _weight = TextEditingController();
  final _volume = TextEditingController();
  final _tMin = TextEditingController();
  final _tMax = TextEditingController();
  bool _dangerous = false;
  final _bodies = <String>{};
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
      _rate.text = o['rate_per_unit'] == null ? '' : '${asNum(o['rate_per_unit'])}';
      _kind = o['cargo_kind'] as String? ?? 'cars';
      if (_kind == 'general') _unit = o['unit'] as String? ?? 't';
      _qty.text = _kind == 'general' ? '${asNum(o['quantity']) ?? ''}' : '';
      _cargoName.text = o['cargo_name'] as String? ?? '';
      _weight.text = '${o['cargo_weight_t'] ?? ''}';
      _volume.text = '${o['cargo_volume_m3'] ?? ''}';
      _tMin.text = '${o['temp_min'] ?? ''}';
      _tMax.text = '${o['temp_max'] ?? ''}';
      _dangerous = o['dangerous'] == true;
      _bodies.addAll(((o['body_type_ids'] as List?) ?? const []).cast<String>());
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
    num? n(TextEditingController c) => num.tryParse(c.text.replaceAll(' ', '').replaceAll(',', '.'));
    final general = _kind == 'general';
    final data = <String, dynamic>{
      'client_id': _client,
      'origin_id': _origin,
      'destination_id': _destination,
      if (ref.read(pricesEnabledProvider)) 'rate_per_unit': n(_rate) ?? 0,
      'cargo_name': general ? _cargoName.text.trim() : null,
      'quantity': general ? n(_qty) : null,
      'cargo_weight_t': general ? n(_weight) : null,
      'cargo_volume_m3': general ? n(_volume) : null,
      'temp_min': n(_tMin),
      'temp_max': n(_tMax),
      'dangerous': _dangerous,
      'body_type_ids': _bodies.toList(),
      'transit_countries': [
        for (final c in _transit.text.split(RegExp(r'[,\s]+'))) if (c.trim().length == 2) c.trim().toUpperCase()
      ],
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    };
    if (_status == 'draft') {
      data['cargo_kind'] = _kind;
      data['unit'] = general ? _unit : 'car';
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

  /// Cars / other cargo switch, cargo line, body type chips (BR-39).
  List<Widget> _cargoFields(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final locked = _status != 'draft';
    final general = _kind == 'general';
    final bodies = ref.watch(bodyTypesProvider).value ?? const [];
    num? n(String? v) => num.tryParse((v ?? '').replaceAll(' ', '').replaceAll(',', '.'));
    Widget numField(TextEditingController c, String label, {bool signed = false, String? Function(String?)? validator}) =>
        TextFormField(
          controller: c,
          keyboardType: TextInputType.numberWithOptions(decimal: true, signed: signed),
          decoration: InputDecoration(labelText: label),
          validator: validator ?? (v) => (v ?? '').trim().isNotEmpty && n(v) == null ? l.errValidation : null,
        );
    return [
      Text(l.cargoKind, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 6),
      SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'cars', icon: const Icon(Icons.directions_car), label: Text(l.cargoKindCars)),
          ButtonSegment(value: 'general', icon: const Icon(Icons.inventory_2_outlined), label: Text(l.cargoKindGeneral)),
        ],
        selected: {_kind},
        onSelectionChanged: locked ? null : (v) => setState(() => _kind = v.first),
      ),
      const SizedBox(height: 12),
      if (general) ...[
        TextFormField(
          controller: _cargoName,
          decoration: InputDecoration(labelText: l.cargoName),
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: numField(_qty, l.quantity, validator: (v) => (n(v) ?? 0) <= 0 ? l.required : null)),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _unit,
              decoration: InputDecoration(labelText: l.unit),
              items: [for (final u in cargoUnits) DropdownMenuItem(value: u, child: Text(unitLongLabel(l, u)))],
              onChanged: locked ? null : (v) => setState(() => _unit = v ?? 't'),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: numField(_weight, l.cargoWeight)),
          const SizedBox(width: 8),
          Expanded(child: numField(_volume, l.cargoVolume)),
        ]),
        const SizedBox(height: 12),
      ],
      Row(children: [
        Expanded(child: numField(_tMin, l.tempMin, signed: true)),
        const SizedBox(width: 8),
        Expanded(
          child: numField(_tMax, l.tempMax, signed: true, validator: (v) {
            final a = n(_tMin.text), b = n(v);
            if ((v ?? '').trim().isNotEmpty && b == null) return l.errValidation;
            return a != null && b != null && a > b ? l.errValidation : null;
          }),
        ),
      ]),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: const Icon(Icons.warning_amber_rounded),
        title: Text(l.dangerous),
        value: _dangerous,
        onChanged: (v) => setState(() => _dangerous = v),
      ),
      Text(l.allowedBodies, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final b in bodies.where((b) => b['active'] == true))
          FilterChip(
            label: Text(locName(b['name'], lang)),
            selected: _bodies.contains(b['id']),
            onSelected: (on) => setState(() => on ? _bodies.add(b['id'] as String) : _bodies.remove(b['id'])),
          ),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(bodyNames(bodies, _bodies.toList(), lang, l), style: Theme.of(context).textTheme.bodySmall),
      ),
      const SizedBox(height: 12),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final refData = ref.watch(refDataProvider);
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final locked = _status != 'draft';
    final prices = ref.watch(pricesEnabledProvider);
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
              ..._cargoFields(context),
              if (prices) ...[
                TextFormField(
                  controller: _rate,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: _kind == 'general'
                          ? '${l.ratePerUnit} (${unitLabel(l, _unit)}), ₸'
                          : '${l.ratePerCar}, ₸'),
                  validator: (v) => num.tryParse((v ?? '').replaceAll(' ', '')) == null ? l.required : null,
                ),
                const SizedBox(height: 12),
              ],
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
