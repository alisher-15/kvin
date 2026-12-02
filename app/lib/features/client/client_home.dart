import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/simple_screens.dart';

final clientOrdersProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  return rows(await sb.from('v_orders').select().neq('status', 'draft').order('loading_at', ascending: false));
});

/// C-2: my orders with progress.
class ClientHome extends ConsumerWidget {
  const ClientHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    return Scaffold(
      appBar: AppBar(title: Text(l.myOrders), actions: commonActions()),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(clientOrdersProvider.future),
        child: AsyncBody(
          value: ref.watch(clientOrdersProvider),
          onRetry: () => ref.invalidate(clientOrdersProvider),
          data: (orders) => ListView(children: [
            if (orders.isEmpty) ...[const SizedBox(height: 80), EmptyState(l.noData)],
            for (final o in orders)
              Card(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: ListTile(
                  title: Text('№${o['number']} · ${locName(o['origin_name'], lang)} ${context.arrow} '
                      '${locName(o['destination_name'], lang)}'),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${l.loadingAt}: ${fmtDateTime(parseTs(o['loading_at']), lang)}'),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 4, children: [
                        StatusChip(orderStatusLabel(l, o['status'] as String?), statusColor(o['status'] as String?)),
                        StatusChip(l.carsCount('${o['cars_count']}'), const Color(0xFF455A64)),
                        StatusChip('${l.trucks}: ${o['trips_count']}', const Color(0xFF1565C0)),
                        StatusChip('${l.delivered}: ${o['trips_closed']}/${o['trips_count']}', const Color(0xFF2E7D32)),
                      ]),
                    ]),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/client/order/${o['id']}'),
                ),
              ),
            const SizedBox(height: 8),
            const AccountCard(),
          ]),
        ),
      ),
    );
  }
}
