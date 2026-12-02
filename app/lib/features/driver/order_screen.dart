import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import 'driver_data.dart';

/// D-5 / D-6: order details, book (30-minute hold) or join the reserve.
class DriverOrderScreen extends ConsumerWidget {
  const DriverOrderScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    final feed = ref.watch(feedProvider);
    final verified = ref.watch(driverStateProvider).value?.verified ?? false;
    final number = feed.value?.where((x) => x['id'] == orderId).firstOrNull?['number'];
    return Scaffold(
      appBar: AppBar(title: Text(l.orderTitle('${number ?? ''}'))),
      body: AsyncBody(
        value: feed,
        onRetry: () => ref.invalidate(feedProvider),
        data: (orders) {
          final o = orders.where((x) => x['id'] == orderId).firstOrNull;
          if (o == null) return EmptyState(l.errOrderNotOpen);
          final free = asNum(o['free_capacity']) ?? 0;
          final general = isGeneral(o);
          final unit = general ? o['unit'] as String? : 'car';
          final bodies = ref.watch(bodyTypesProvider).value ?? const <Json>[];
          final myStatus = o['my_booking_status'] as String?;
          final engaged = myStatus != null && activeBookingStatuses.contains(myStatus);
          return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            SectionCard(
              title: '${locName(o['origin_name'], lang)} ${context.arrow} ${locName(o['destination_name'], lang)}',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                InfoRow(l.loadingAt, fmtDateTime(parseTs(o['loading_at']), lang)),
                InfoRow(l.transit, ((o['transit_countries'] as List?) ?? const []).join(', ').ifEmpty('—')),
                if (general) ...[
                  InfoRow(l.cargo, '${o['cargo_name'] ?? ''}'),
                  InfoRow(l.quantity, fmtQty(l, asNum(o['quantity']), unit, lang)),
                  if (o['cargo_weight_t'] != null) InfoRow(l.cargoWeight, fmtNum(asNum(o['cargo_weight_t']), lang)),
                  if (o['cargo_volume_m3'] != null) InfoRow(l.cargoVolume, fmtNum(asNum(o['cargo_volume_m3']), lang)),
                ] else
                  InfoRow(l.cars, '${o['cars_count']}'),
                InfoRow(l.allowedBodies, bodyNames(bodies, o['body_type_ids'] as List?, lang, l)),
                if (o['my_capacity'] != null) InfoRow(l.capacityGeneric, l.truckTakes(fmtQty(l, asNum(o['my_capacity']), unit, lang))),
                InfoRow(general ? l.freeQtyLabel : l.freePlacesLabel, free > 0 ? fmtQty(l, free, unit, lang) : l.onlyReserve),
                InfoRow(l.reserve, '${o['reserve_count']}'),
                if (o['rate_per_unit'] != null)
                  InfoRow(general ? l.ratePerUnitOf(unitLabel(l, unit)) : l.ratePerCar,
                      fmtMoney(asNum(o['rate_per_unit']), lang, o['currency'] as String)),
                InfoRow(l.deposit, fmtMoney(asNum(o['deposit_amount']), lang)),
                InfoRow(l.status, orderStatusLabel(l, o['status'] as String?)),
                const SizedBox(height: 6),
                CargoBadges(o),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: !verified
                  ? Text(l.completeVerification, textAlign: TextAlign.center)
                  : engaged
                      ? FilledButton.tonal(
                          onPressed: () => context.push('/driver/booking/${o['my_booking_id']}'),
                          child: Text(bookingStatusLabel(l, myStatus)),
                        )
                      : FilledButton.icon(
                          icon: Icon(free > 0 ? Icons.how_to_reg : Icons.hourglass_top),
                          label: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(free > 0 ? l.bookAction : l.joinReserve),
                          ),
                          onPressed: () async {
                            String? bookingId;
                            final ok = await runAction(context, () async {
                              bookingId = await rpc(free > 0 ? 'driver_book' : 'driver_join_reserve',
                                  {'p_order': orderId}) as String;
                            });
                            ref.invalidate(feedProvider);
                            ref.invalidate(myBookingsProvider);
                            if (ok && context.mounted) context.pushReplacement('/driver/booking/$bookingId');
                          },
                        ),
            ),
          ]);
        },
      ),
    );
  }
}

extension on String {
  String ifEmpty(String v) => isEmpty ? v : this;
}
