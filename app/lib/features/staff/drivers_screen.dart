import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import 'driver_account.dart';
import 'staff_shell.dart';

final staffDriversProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, filter) async {
  var q = sb.from('v_drivers').select();
  if (filter == 'blocked') {
    q = q.eq('status', 'blocked');
  } else if (filter != 'all') {
    q = q.eq('verification_status', filter);
  }
  return rows(await q.order('created_at', ascending: false).limit(500));
});

/// A-2: drivers with verification filter.
class StaffDriversScreen extends ConsumerStatefulWidget {
  const StaffDriversScreen({super.key});

  @override
  ConsumerState<StaffDriversScreen> createState() => _StaffDriversScreenState();
}

class _StaffDriversScreenState extends ConsumerState<StaffDriversScreen> {
  String _filter = 'pending';
  String _q = '';
  String? _body;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final filters = {
      'pending': l.verifPending,
      'verified': l.verifVerified,
      'rejected': l.verifRejected,
      'incomplete': l.verifIncomplete,
      'expired': l.verifExpired,
      'blocked': l.blocked,
      'all': l.all,
    };
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.person_add_alt),
        label: Text(l.addDriver),
        onPressed: () async {
          if (await showAddDriverDialog(context)) {
            setState(() => _filter = 'all');
            ref.invalidate(staffDriversProvider);
          }
        },
      ),
      body: StaffPage(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l.search, isDense: true),
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Wrap(runSpacing: 6, children: [
            for (final e in filters.entries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: _filter == e.key,
                  onSelected: (_) => setState(() => _filter = e.key),
                ),
              ),
          ]),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(runSpacing: 6, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                  label: Text(l.anyBody), selected: _body == null, onSelected: (_) => setState(() => _body = null)),
            ),
            for (final b in ref.watch(bodyTypesProvider).value ?? const <Json>[])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(locName(b['name'], context.lang)),
                  selected: _body == b['id'],
                  onSelected: (_) => setState(() => _body = b['id'] as String),
                ),
              ),
          ]),
          ),
        ),
        Expanded(
          child: AsyncBody(
            value: ref.watch(staffDriversProvider(_filter)),
            onRetry: () => ref.invalidate(staffDriversProvider(_filter)),
            data: (list) {
              final items = list.where((d) {
                if (_body != null && d['body_type_id'] != _body) return false;
                if (_q.isEmpty) return true;
                return '${d['full_name'] ?? ''} ${d['phone']} ${d['tractor_plate'] ?? ''}'.toLowerCase().contains(_q);
              }).toList();
              if (items.isEmpty) return EmptyState(l.noData);
              return ListView.separated(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (c, i) {
                  final d = items[i];
                  final v = d['verification_status'] as String?;
                  return RowTile(
                    leading: Monogram(initials(d['full_name'] as String?)),
                    title: Text(d['full_name'] as String? ?? fmtPhone(d['phone'] as String?)),
                    subtitle: Text('${fmtPhone(d['phone'] as String?)} · ${d['tractor_plate'] ?? '—'} · '
                        '${d['body_name'] == null ? '—' : locName(d['body_name'], context.lang)} · '
                        '${truckCapacityLine(l, d, context.lang)}${d['has_adr'] == true ? ' · ADR' : ''}'),
                    trailing: Wrap(spacing: 6, children: [
                      if ((d['docs_pending'] as num? ?? 0) > 0)
                        Badge(label: Text('${d['docs_pending']}'), child: const Icon(Icons.description_outlined)),
                      if (d['must_change_password'] == true)
                        StatusChip(l.tempPasswordNotChanged, statusColor('pending')),
                      if (d['status'] == 'blocked') StatusChip(l.blocked, statusColor('blocked')),
                      StatusChip(verificationLabel(l, v), statusColor(v)),
                    ]),
                    onTap: () => context.go('/staff/drivers/${d['id']}'),
                  );
                },
              );
            },
          ),
        ),
      ]),
      ),
    );
  }
}
