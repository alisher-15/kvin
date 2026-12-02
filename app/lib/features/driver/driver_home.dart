import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/simple_screens.dart';
import 'driver_data.dart';

class DriverHome extends ConsumerStatefulWidget {
  const DriverHome({super.key});

  @override
  ConsumerState<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends ConsumerState<DriverHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    ref.listen(myBookingsChangesProvider, (_, _) {
      ref.invalidate(myBookingsProvider);
      ref.invalidate(feedProvider);
    });
    final state = ref.watch(driverStateProvider);
    return Scaffold(
      appBar: AppBar(title: Text([l.tabOrders, l.tabMyTrips, l.profile][_tab]), actions: commonActions()),
      body: Column(children: [
        if (state.value != null && !state.value!.verified) _VerificationBanner(state.value!),
        Expanded(
          child: switch (_tab) {
            0 => const _OrdersTab(),
            1 => const _MyTripsTab(),
            _ => const _ProfileTab(),
          },
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.list_alt), label: l.tabOrders),
          NavigationDestination(icon: const Icon(Icons.local_shipping_outlined), label: l.tabMyTrips),
          NavigationDestination(icon: const Icon(Icons.person_outline), label: l.profile),
        ],
      ),
    );
  }
}

class _VerificationBanner extends StatelessWidget {
  const _VerificationBanner(this.state);
  final DriverState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final color = statusColor(state.verification);
    return Material(
      color: color.withValues(alpha: 0.1),
      child: ListTile(
        leading: Icon(Icons.verified_user_outlined, color: color),
        title: Text(verificationLabel(l, state.verification)),
        subtitle: Text(l.completeVerification),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/driver/onboarding'),
      ),
    );
  }
}

class _OrdersTab extends ConsumerWidget {
  const _OrdersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(feedProvider.future),
      child: AsyncBody(
        value: ref.watch(feedProvider),
        onRetry: () => ref.invalidate(feedProvider),
        data: (orders) => orders.isEmpty
            ? ListView(children: [const SizedBox(height: 80), EmptyState(l.noOrders)])
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: orders.length,
                itemBuilder: (c, i) => OrderFeedCard(orders[i]),
              ),
      ),
    );
  }
}

class OrderFeedCard extends StatelessWidget {
  const OrderFeedCard(this.o, {super.key});
  final Json o;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final free = asNum(o['free_capacity']) ?? 0;
    final myStatus = o['my_booking_status'] as String?;
    final general = isGeneral(o);
    final unit = o['unit'] as String?;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/driver/order/${o['id']}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${locName(o['origin_name'], lang)} ${context.arrow} ${locName(o['destination_name'], lang)}',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              Text('№${o['number']}', style: Theme.of(context).textTheme.labelMedium),
            ]),
            const SizedBox(height: 6),
            Text('${l.loadingAt}: ${fmtDateTime(parseTs(o['loading_at']), lang)}'),
            if (general) ...[
              const SizedBox(height: 4),
              Text(cargoLine(l, o, lang), style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
            if (o['my_capacity'] != null && asNum(o['my_capacity'])! > 0) ...[
              const SizedBox(height: 4),
              Text(l.truckTakes(fmtQty(l, asNum(o['my_capacity']), general ? unit : 'car', lang)),
                  style: TextStyle(color: Theme.of(context).colorScheme.primary)),
            ],
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              if (!general) StatusChip(l.carsCount('${o['cars_count']}'), const Color(0xFF455A64)),
              free > 0
                  ? StatusChip(general ? l.freeQty(fmtQty(l, free, unit, lang)) : l.freePlaces(fmtNum(free, lang)),
                      const Color(0xFF2E7D32))
                  : StatusChip(l.onlyReserve, const Color(0xFFEF6C00)),
              if (o['rate_per_unit'] != null)
                StatusChip(
                    '${general ? l.ratePerUnitOf(unitLabel(l, unit)) : l.ratePerCar}: '
                    '${fmtMoney(asNum(o['rate_per_unit']), lang, o['currency'] as String)}',
                    const Color(0xFF1565C0)),
              if (o['dangerous'] == true) StatusChip('⚠ ${l.dangerous}', const Color(0xFFC62828)),
              if (tempLine(l, o) != null) StatusChip('❄ ${tempLine(l, o)}', const Color(0xFF1565C0)),
              StatusChip('${l.deposit}: ${fmtMoney(asNum(o['deposit_amount']), lang)}', const Color(0xFF6A1B9A)),
              if (myStatus != null && activeBookingStatuses.contains(myStatus))
                StatusChip(bookingStatusLabel(l, myStatus), statusColor(myStatus)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _MyTripsTab extends ConsumerWidget {
  const _MyTripsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(myBookingsProvider.future),
      child: AsyncBody(
        value: ref.watch(myBookingsProvider),
        onRetry: () => ref.invalidate(myBookingsProvider),
        data: (list) => list.isEmpty
            ? ListView(children: [const SizedBox(height: 80), EmptyState(l.noData)])
            : ListView.builder(
                itemCount: list.length,
                itemBuilder: (c, i) {
                  final b = list[i];
                  final tripStatus = b['trip_status'] as String?;
                  return Card(
                    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: ListTile(
                      title: Text('№${b['order_number']} · ${locName(b['origin_name'], lang)} ${context.arrow} '
                          '${locName(b['destination_name'], lang)}'),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(spacing: 6, runSpacing: 4, children: [
                          StatusChip(bookingStatusLabel(l, b['status'] as String?), statusColor(b['status'] as String?)),
                          if (tripStatus != null) StatusChip(tripStatusLabel(l, tripStatus), statusColor(tripStatus)),
                          if (b['deposit_status'] != null)
                            StatusChip('${l.deposit}: ${depositStatusLabel(l, b['deposit_status'] as String?)}',
                                statusColor(b['deposit_status'] as String?)),
                          if (b['payout_status'] != null)
                            StatusChip(
                                ref.watch(pricesEnabledProvider) && b['payout_settled_at'] == null
                                    ? '${fmtMoney(asNum(b['payout_total']), lang)} · '
                                        '${payoutStatusLabel(l, b['payout_status'] as String?)}'
                                    : (b['payout_status'] == 'paid' ? l.payoutSettled : l.payoutToPay),
                                statusColor(b['payout_status'] as String?)),
                        ]),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(b['trip_id'] != null && tripStatus != 'cancelled'
                          ? '/driver/trip/${b['trip_id']}'
                          : '/driver/booking/${b['id']}'),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _ProfileTab extends ConsumerWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final state = ref.watch(driverStateProvider);
    return ListView(children: [
      const AccountCard(),
      AsyncBody(
        value: state,
        data: (s) => SectionCard(
          title: l.stepTruck,
          actions: [
            TextButton(onPressed: () => context.push('/driver/onboarding'), child: Text(l.edit)),
          ],
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InfoRow(l.verificationStatus, verificationLabel(l, s.verification)),
            if (s.truck != null) ...[
              InfoRow(l.tractorPlate, s.truck!['tractor_plate'] as String),
              InfoRow(l.trailerPlate, s.truck!['trailer_plate'] as String),
              InfoRow(l.bodyType, bodyName(ref.watch(bodyTypesProvider).value ?? const [],
                  s.truck!['body_type_id'] as String?, context.lang)),
              InfoRow(l.capacityGeneric, truckCapacityLine(l, s.truck!, context.lang)),
            ],
          ]),
        ),
      ),
    ]);
  }
}
