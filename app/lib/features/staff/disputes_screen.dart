import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/trip_widgets.dart';
import 'staff_shell.dart';
import '../../core/theme.dart';

final disputesProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  return rows(await sb.from('v_trips').select().inFilter('status', ['disputed', 'unloaded']).order('updated_at'));
});

/// A-12: open disputes and trips waiting for client acceptance (BR-30, BR-31).
class StaffDisputesScreen extends ConsumerWidget {
  const StaffDisputesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    return StaffPage(
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(disputesProvider.future),
        child: AsyncBody(
          value: ref.watch(disputesProvider),
          onRetry: () => ref.invalidate(disputesProvider),
          data: (list) => list.isEmpty
              ? ListView(children: [EmptyState(l.noData, icon: Icons.gavel_outlined)])
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (c, i) {
                    final t = list[i];
                    return RowTile(
                      leading: Monogram('',
                          icon: t['status'] == 'disputed' ? Icons.report_problem_outlined : Icons.hourglass_bottom,
                          color: t['status'] == 'disputed' ? Kvin.danger : Kvin.warning),
                      title: Text('№${t['order_number']} · ${t['tractor_plate'] ?? ''} · ${t['driver_name'] ?? ''}'),
                      subtitle: Text([
                        '${locName(t['origin_name'], lang)} ${context.arrow} ${locName(t['destination_name'], lang)}',
                        if (t['client_comment'] != null) '«${t['client_comment']}»',
                        if (t['unloaded_at'] != null) fmtDateTime(parseTs(t['unloaded_at']), lang),
                      ].join(' · ')),
                      trailing: TripStatusChip(t['status'] as String?),
                      onTap: () => context.go('/staff/trips/${t['id']}'),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
