import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/simple_screens.dart';
import '../../core/theme.dart';

final clientOrdersProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  return rows(await sb.from('v_orders').select().neq('status', 'draft').order('loading_at', ascending: false));
});

/// C-2: my orders with progress.
class ClientHome extends ConsumerWidget {
  const ClientHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.myOrders), actions: commonActions()),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(clientOrdersProvider.future),
        child: AsyncBody(
          value: ref.watch(clientOrdersProvider),
          onRetry: () => ref.invalidate(clientOrdersProvider),
          data: (orders) => ListView(padding: const EdgeInsets.only(top: 10, bottom: 24), children: [
            if (orders.isEmpty) ...[const SizedBox(height: 80), EmptyState(l.noData)],
            for (final o in orders) _ClientOrderCard(o),
            const SizedBox(height: 8),
            const AccountCard(),
          ]),
        ),
      ),
    );
  }
}


class _ClientOrderCard extends StatelessWidget {
  const _ClientOrderCard(this.o);
  final Json o;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final t = Theme.of(context).textTheme;
    final total = (o['trips_count'] as num?)?.toInt() ?? 0;
    final closed = (o['trips_closed'] as num?)?.toInt() ?? 0;
    final moving = (o['trips_moving'] as num?)?.toInt() ?? 0;
    void open() => context.push('/client/order/${o['id']}');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Pressable(
        onTap: open,
        child: Material(
          color: Kvin.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Kvin.radiusL),
            side: const BorderSide(color: Kvin.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text('№${o['number']} · ${fmtDateTime(parseTs(o['loading_at']), lang)}',
                        style: t.labelMedium?.copyWith(color: Kvin.textMuted, fontFeatures: Kvin.tabular)),
                  ),
                  StatusChip(orderStatusLabel(l, o['status'] as String?), statusColor(o['status'] as String?)),
                ]),
                const SizedBox(height: 8),
                Text('${locName(o['origin_name'], lang)} ${context.arrow} ${locName(o['destination_name'], lang)}',
                    style: t.titleLarge),
                const SizedBox(height: 2),
                Text(isGeneral(o) ? cargoLine(l, o, lang) : l.carsCount('${o['cars_count']}'),
                    style: t.bodyMedium?.copyWith(color: Kvin.textSecondary)),
                const SizedBox(height: 14),
                DeliveryBar(closed: closed, moving: moving, total: total),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: Text('${l.delivered}: $closed/$total',
                        style: t.bodySmall?.copyWith(color: Kvin.success, fontFeatures: Kvin.tabular)),
                  ),
                  Text(
                    isGeneral(o)
                        ? l.progressQty(fmtNum(asNum(o['qty_moving']) ?? 0, lang),
                            fmtQty(l, orderQuantity(o), o['unit'] as String?, lang))
                        : l.progressTrucks('$moving', '$total'),
                    style: t.bodySmall?.copyWith(color: Kvin.goldLight, fontFeatures: Kvin.tabular),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
