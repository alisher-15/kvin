import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'staff_shell.dart';
import 'staff_tones.dart';

final staffOrdersProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, filter) async {
  var q = sb.from('v_orders').select();
  if (filter == 'open') {
    q = q.inFilter('status', ['draft', 'published', 'staffed', 'in_progress']);
  } else if (filter != 'all') {
    q = q.eq('status', filter);
  }
  return rows(await q.order('loading_at', ascending: filter != 'completed').limit(300));
});

class StaffOrdersScreen extends ConsumerStatefulWidget {
  const StaffOrdersScreen({super.key});

  @override
  ConsumerState<StaffOrdersScreen> createState() => _StaffOrdersScreenState();
}

class _StaffOrdersScreenState extends ConsumerState<StaffOrdersScreen> {
  String _filter = 'open';
  String _kind = 'all';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final filters = {
      'open': l.dashOpenOrders,
      'draft': l.osDraft,
      'published': l.osPublished,
      'staffed': l.osStaffed,
      'in_progress': l.osInProgress,
      'completed': l.osCompleted,
      'cancelled': l.osCancelled,
      'all': l.all,
    };
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(l.newOrder),
        onPressed: () => context.go('/staff/orders/new'),
      ),
      body: StaffPage(
        child: Column(children: [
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
              for (final e in {'all': l.all, 'cars': l.cargoKindCars, 'general': l.cargoKindGeneral}.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: _kind == e.key,
                    onSelected: (_) => setState(() => _kind = e.key),
                  ),
                ),
            ]),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(staffOrdersProvider(_filter).future),
              child: AsyncBody(
                value: ref.watch(staffOrdersProvider(_filter)),
                onRetry: () => ref.invalidate(staffOrdersProvider(_filter)),
                data: (all) {
                  final list = _kind == 'all' ? all : all.where((o) => (o['cargo_kind'] ?? 'cars') == _kind).toList();
                  return list.isEmpty
                    ? ListView(children: [EmptyState(l.noData)])
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 96),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
                        itemBuilder: (c, i) {
                          final o = list[i];
                          final s = o['status'] as String?;
                          final receipts = (o['receipts_pending'] as num?)?.toInt() ?? 0;
                          return RowTile(
                            leading: Monogram('${o['number']}', color: Kvin.goldLight),
                            title: Text('${locName(o['origin_name'], lang)} ${context.arrow} '
                                '${locName(o['destination_name'], lang)}  ·  ${o['client_name'] ?? ''}'),
                            subtitle: Text([
                              fmtDateTime(parseTs(o['loading_at']), lang),
                              cargoLine(l, o, lang),
                              isGeneral(o)
                                  ? l.freeQty(fmtQty(l, asNum(o['free_capacity']), o['unit'] as String?, lang))
                                  : l.freePlaces('${o['free_capacity']}'),
                              '${l.trucks}: ${o['trips_count']}',
                              if (o['dangerous'] == true) l.dangerous,
                              ?tempLine(l, o),
                            ].join(' · ')),
                            trailing: Wrap(spacing: 6, children: [
                              if (receipts > 0)
                                Tooltip(
                                  message: l.dashReceipts,
                                  child: Badge(
                                      backgroundColor: Kvin.gold,
                                      textColor: Kvin.onGold,
                                      label: Text('$receipts'),
                                      child: const Icon(Icons.receipt_long, color: Kvin.gold)),
                                ),
                              StatusChip(orderStatusLabel(l, s), staffOrderColor(o)),
                            ]),
                            onTap: () => context.go('/staff/orders/${o['id']}'),
                          );
                        },
                      );
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
