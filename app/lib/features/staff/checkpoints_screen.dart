import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../common/route_widgets.dart' show CodeBadge, countryDir;
import 'staff_shell.dart';

/// Every checkpoint, active or not (the admin directory; routes use only active ones).
final checkpointsAdminProvider = FutureProvider.autoDispose<List<Json>>(
    (ref) async => rows(await sb.from('checkpoints').select().order('country_a').order('code')));

/// Admin: «Справочник КПП» — the border crossings the route scheme, auto marks and ETA are built on.
class StaffCheckpointsScreen extends ConsumerWidget {
  const StaffCheckpointsScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [Json? row]) async {
    if (await showDialog<bool>(context: context, builder: (_) => _CheckpointDialog(row: row)) == true) {
      ref.invalidate(checkpointsAdminProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(l.addCheckpoint),
        onPressed: () => _edit(context, ref),
      ),
      body: StaffPage(
        maxWidth: 960,
        child: AsyncBody(
          value: ref.watch(checkpointsAdminProvider),
          onRetry: () => ref.invalidate(checkpointsAdminProvider),
          data: (list) => list.isEmpty
              ? EmptyState(l.noCheckpoints, icon: Icons.share_location_outlined)
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
                  itemBuilder: (c, i) {
                    final cp = list[i];
                    final active = cp['active'] != false;
                    final a = cp['country_a'] as String?, b = cp['country_b'] as String?;
                    return RowTile(
                      leading: Monogram('', icon: Icons.flag_outlined, color: active ? Kvin.goldLight : Kvin.textMuted),
                      title: Row(children: [
                        Flexible(child: Text(locName(cp['name'], lang), overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 8),
                        CodeBadge(countryDir(a, b)),
                      ]),
                      subtitle: Text([
                        '${countryName(l, a)} — ${countryName(l, b)}',
                        '${cp['code'] ?? ''}',
                        '${_coord(cp['lat'])}, ${_coord(cp['lon'])}',
                        '${l.radiusKm}: ${cp['radius_km'] ?? '—'}',
                        if (!active) l.checkpointInactive,
                      ].join(' · ')),
                      trailing: Switch(
                        value: active,
                        onChanged: (v) async {
                          await runAction(context,
                              () async => rpc('staff_set_checkpoint_active', {'p_id': cp['id'], 'p_active': v}));
                          ref.invalidate(checkpointsAdminProvider);
                        },
                      ),
                      onTap: () => _edit(context, ref, cp),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

String _coord(dynamic v) => asNum(v)?.toStringAsFixed(4) ?? '—';

class _CheckpointDialog extends StatefulWidget {
  const _CheckpointDialog({this.row});
  final Json? row;

  @override
  State<_CheckpointDialog> createState() => _CheckpointDialogState();
}

class _CheckpointDialogState extends State<_CheckpointDialog> {
  late final _names = {
    for (final lang in ['ru', 'kk', 'en', 'fa'])
      lang: TextEditingController(text: (widget.row?['name'] as Map?)?[lang] as String? ?? ''),
  };
  late final _code = TextEditingController(text: widget.row?['code'] as String? ?? '');
  late final _lat = TextEditingController(text: '${widget.row?['lat'] ?? ''}');
  late final _lon = TextEditingController(text: '${widget.row?['lon'] ?? ''}');
  late final _radius = TextEditingController(text: '${widget.row?['radius_km'] ?? 5}');
  late String? _a = widget.row?['country_a'] as String?;
  late String? _b = widget.row?['country_b'] as String?;
  late bool _active = widget.row?['active'] as bool? ?? true;

  static num? _num(TextEditingController c) => num.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    for (final c in [..._names.values, _code, _lat, _lon, _radius]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final labels = {'ru': l.nameRu, 'kk': l.nameKk, 'en': l.nameEn, 'fa': l.nameFa};
    final decimal = [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]'))];
    Widget country(String label, String? value, ValueChanged<String?> set) => DropdownButtonFormField<String>(
          initialValue: countryCodes.contains(value) ? value : null,
          decoration: InputDecoration(labelText: label),
          items: [
            for (final c in countryCodes) DropdownMenuItem(value: c, child: Text('$c · ${countryName(l, c)}')),
          ],
          onChanged: set,
        );
    return AlertDialog(
      title: Text(widget.row == null ? l.addCheckpoint : l.checkpointsDirectory),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final e in _names.entries) ...[
              TextField(
                controller: e.value,
                textDirection: e.key == 'fa' ? TextDirection.rtl : null,
                decoration: InputDecoration(labelText: labels[e.key]),
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _code,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_]'))],
              decoration: InputDecoration(labelText: l.code, helperText: 'a–z, 0–9, _'),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: country(l.countryA, _a, (v) => setState(() => _a = v))),
              const SizedBox(width: 8),
              Expanded(child: country(l.countryB, _b, (v) => setState(() => _b = v))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _lat,
                  inputFormatters: decimal,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: InputDecoration(labelText: l.latitude),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _lon,
                  inputFormatters: decimal,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: InputDecoration(labelText: l.longitude),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _radius,
              inputFormatters: decimal,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l.radiusKm, helperText: '0.5 – 30'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              title: Text(_active ? l.checkpointActive : l.checkpointInactive),
              onChanged: (v) => setState(() => _active = v),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: () async {
            final lat = _num(_lat), lon = _num(_lon), radius = _num(_radius);
            if (_names['ru']!.text.trim().isEmpty ||
                !RegExp(r'^[a-z0-9_]+$').hasMatch(_code.text.trim().toLowerCase()) ||
                _a == null ||
                _b == null ||
                _a == _b ||
                lat == null ||
                lat.abs() > 90 ||
                lon == null ||
                lon.abs() > 180 ||
                radius == null ||
                radius < 0.5 ||
                radius > 30) {
              showSnack(context, l.errValidation, error: true);
              return;
            }
            final data = {
              if (widget.row != null) 'id': widget.row!['id'],
              'code': _code.text.trim().toLowerCase(),
              'name': {for (final e in _names.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()},
              'country_a': _a,
              'country_b': _b,
              'lat': lat,
              'lon': lon,
              'radius_km': radius,
              'active': _active,
            };
            final ok = await runAction(context, () async => rpc('staff_upsert_checkpoint', {'p': data}), success: l.saved);
            if (ok && context.mounted) Navigator.pop(context, true);
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}
