import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/simple_screens.dart';
import 'client_order_screen.dart';
import '../../core/theme.dart';

final clientOrdersProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  return rows(await sb.from('v_orders').select().neq('status', 'draft').order('loading_at', ascending: false));
});

/// C-2: my orders with progress. K-6: on a wide screen the list stays on the left and the
/// selected order (map, scheme, trucks) opens on the right.
class ClientHome extends ConsumerStatefulWidget {
  const ClientHome({super.key});

  @override
  ConsumerState<ClientHome> createState() => _ClientHomeState();
}

class _ClientHomeState extends ConsumerState<ClientHome> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final list = RefreshIndicator(
      onRefresh: () => ref.refresh(clientOrdersProvider.future),
      child: AsyncBody(
        value: ref.watch(clientOrdersProvider),
        onRetry: () => ref.invalidate(clientOrdersProvider),
        data: (orders) => ListView(
          padding: const EdgeInsets.only(top: 10, bottom: 24),
          children: [
            if (orders.isEmpty) ...[
              const SizedBox(height: 80),
              EmptyState(l.trkNoOrdersClient, icon: Icons.inventory_2_outlined),
            ],
            for (final o in orders)
              _ClientOrderCard(
                o,
                selected: wide && _selected == o['id'],
                onOpen: wide
                    ? () => setState(() => _selected = o['id'] as String)
                    : () => context.push('/client/order/${o['id']}'),
              ),
            const SizedBox(height: 8),
            const AccountCard(),
          ],
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.myOrders), actions: commonActions()),
      body: !wide
          ? MaxWidth(child: list)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 460, child: list),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _selected == null
                      ? EmptyState(l.trkSelectOrder, icon: Icons.map_outlined)
                      : ClientOrderScreen(key: ValueKey(_selected), orderId: _selected!, embedded: true),
                ),
              ],
            ),
    );
  }
}

class _ClientOrderCard extends StatelessWidget {
  const _ClientOrderCard(this.o, {required this.onOpen, this.selected = false});
  final Json o;
  final VoidCallback onOpen;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final t = Theme.of(context).textTheme;
    final total = (o['trips_count'] as num?)?.toInt() ?? 0;
    final delivered = (o['trips_delivered'] as num?)?.toInt() ?? (o['trips_closed'] as num?)?.toInt() ?? 0;
    // trips_moving counts every trip that has left loading, delivered ones too (K-4)
    final moving = ((((o['trips_moving'] as num?)?.toInt() ?? 0) - delivered).clamp(0, total)).toInt();
    final stage = orderClientStage(o);
    final general = isGeneral(o);
    final qtyMoving = asNum(o['qty_moving']) ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Pressable(
        onTap: onOpen,
        child: Material(
          color: selected ? Kvin.surfaceHigh : Kvin.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Kvin.radiusL),
            side: BorderSide(color: selected ? Kvin.gold.withValues(alpha: 0.55) : Kvin.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '№${o['number']} · ${fmtDateTime(parseTs(o['loading_at']), lang)}',
                          style: t.labelMedium?.copyWith(color: Kvin.textMuted, fontFeatures: Kvin.tabular),
                        ),
                      ),
                      StatusChip(clientStageLabel(l, stage), toneColor(stageTone(stage))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${locName(o['origin_name'], lang)} ${context.arrow} ${locName(o['destination_name'], lang)}',
                    style: t.titleLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    general ? cargoLine(l, o, lang) : l.carsCount('${o['cars_count']}'),
                    style: t.bodyMedium?.copyWith(color: Kvin.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  if (total == 0 && stage == 'searching')
                    Row(
                      children: [
                        const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 10),
                        Text(l.trkSearching, style: t.bodyMedium?.copyWith(color: Kvin.info)),
                      ],
                    )
                  else if (total > 0) ...[
                    DeliveryBar(closed: delivered, moving: moving, total: total),
                    const SizedBox(height: 8),
                    // S2b: other cargo shows the tonnage on the way («21,5 из 100 т»), cars the trucks on
                    // the way («В пути 1 из 5 машин»); for cars nothing on the right while no truck is on the way.
                    DeliveryCaption(
                      delivered: delivered,
                      moving: moving,
                      total: total,
                      movingText: general
                          ? l.progressQty(
                              fmtNum(qtyMoving, lang),
                              fmtQty(l, orderQuantity(o), o['unit'] as String?, lang),
                            )
                          : moving > 0
                          ? l.progressTrucks('$moving', '$total')
                          : null,
                      // shipped tonnage counts delivered trucks too: neutral gold, not the blue «on the way»
                      movingColor: general ? Kvin.goldLight : Kvin.info,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
