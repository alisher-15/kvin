import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
          final free = (o['free_capacity'] as num?)?.toInt() ?? 0;
          final myStatus = o['my_booking_status'] as String?;
          final engaged = myStatus != null && activeBookingStatuses.contains(myStatus);
          return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            SectionCard(
              title: '${locName(o['origin_name'], lang)} ${context.arrow} ${locName(o['destination_name'], lang)}',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                InfoRow(l.loadingAt, fmtDateTime(parseTs(o['loading_at']), lang)),
                InfoRow(l.transit, ((o['transit_countries'] as List?) ?? const []).join(', ').ifEmpty('—')),
                InfoRow(l.cars, '${o['cars_count']}'),
                InfoRow(l.freePlacesLabel, free > 0 ? '$free' : l.onlyReserve),
                InfoRow(l.reserve, '${o['reserve_count']}'),
                InfoRow(l.ratePerCar, fmtMoney(asNum(o['rate_per_car']), lang, o['currency'] as String)),
                InfoRow(l.deposit, fmtMoney(asNum(o['deposit_amount']), lang)),
                InfoRow(l.status, orderStatusLabel(l, o['status'] as String?)),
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
