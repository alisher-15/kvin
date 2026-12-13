import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/simple_screens.dart';
import 'display_prefs.dart';
import 'driver_data.dart';
import '../../core/theme.dart';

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
            ? ListView(children: [const SizedBox(height: 80), EmptyState(l.trkNoOrdersDriver, icon: Icons.inbox_outlined)])
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 24),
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
    final t = Theme.of(context).textTheme;
    final booked = myStatus != null && activeBookingStatuses.contains(myStatus);
    void open() => context.push('/driver/order/${o['id']}');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Pressable(
        onTap: open,
        child: Material(
          color: Kvin.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Kvin.radiusL),
            side: BorderSide(color: booked ? Kvin.gold.withValues(alpha: 0.5) : Kvin.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text('№${o['number']} · ${fmtDateTime(parseTs(o['loading_at']), lang)}',
                        style: t.labelMedium?.copyWith(color: Kvin.textMuted, fontFeatures: Kvin.tabular)),
                  ),
                  booked
                      ? StatusChip(bookingStatusLabel(l, myStatus), toneColor(bookingTone('driver', myStatus)))
                      : free > 0
                          ? StatusChip(
                              general ? l.freeQty(fmtQty(l, free, unit, lang)) : l.freePlaces(fmtNum(free, lang)),
                              toneColor(Tone.you))
                          : StatusChip(l.onlyReserve, toneColor(Tone.neutral)),
                ]),
                const SizedBox(height: 8),
                Text('${locName(o['origin_name'], lang)} ${context.arrow} ${locName(o['destination_name'], lang)}',
                    style: t.titleLarge),
                const SizedBox(height: 4),
                Text(general ? cargoLine(l, o, lang) : l.carsCount('${o['cars_count']}'),
                    style: t.bodyMedium?.copyWith(color: Kvin.textSecondary)),
                if (o['my_capacity'] != null && asNum(o['my_capacity'])! > 0) ...[
                  const SizedBox(height: 2),
                  Text(l.truckTakes(fmtQty(l, asNum(o['my_capacity']), general ? unit : 'car', lang)),
                      style: t.bodyMedium?.copyWith(color: Kvin.goldLight)),
                ],
                if (o['dangerous'] == true || tempLine(l, o) != null) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    if (o['dangerous'] == true) StatusChip(l.dangerous, Kvin.danger),
                    if (tempLine(l, o) != null) StatusChip(tempLine(l, o)!, Kvin.info),
                  ]),
                ],
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (o['rate_per_unit'] != null)
                    Expanded(
                      child: MoneyFact(
                        label: general ? l.ratePerUnitOf(unitLabel(l, unit)) : l.ratePerCar,
                        value: fmtMoney(asNum(o['rate_per_unit']), lang, o['currency'] as String),
                        accent: true,
                      ),
                    ),
                  Expanded(
                    child: MoneyFact(label: l.deposit, value: fmtMoney(asNum(o['deposit_amount']), lang)),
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
            ? ListView(children: [
                const SizedBox(height: 80),
                EmptyState(l.trkNoTripsDriver, icon: Icons.local_shipping_outlined),
              ])
            : ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 10),
                itemCount: list.length,
                itemBuilder: (c, i) {
                  final b = list[i];
                  final tripStatus = b['trip_status'] as String?;
                  return Card(
                    margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                      title: Text('№${b['order_number']} · ${locName(b['origin_name'], lang)} ${context.arrow} '
                          '${locName(b['destination_name'], lang)}'),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(spacing: 6, runSpacing: 4, children: [
                          StatusChip(bookingStatusLabel(l, b['status'] as String?),
                              toneColor(bookingTone('driver', b['status'] as String?))),
                          if (tripStatus != null)
                            StatusChip(tripStatusLabel(l, tripStatus), toneColor(tripTone('driver', tripStatus))),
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
    final display = ref.watch(displayPrefsProvider);
    return ListView(children: [
      const AccountCard(),
      // G-6: large text and high contrast for the cab and the sun (off by default)
      SectionCard(
        title: l.trkDisplay,
        child: Column(children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.format_size),
            title: Text(l.trkBigFont),
            subtitle: Text(l.trkBigFontHint),
            value: display.bigFont,
            onChanged: (v) => ref.read(displayPrefsProvider.notifier).setBigFont(v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.contrast),
            title: Text(l.trkHighContrast),
            subtitle: Text(l.trkHighContrastHint),
            value: display.highContrast,
            onChanged: (v) => ref.read(displayPrefsProvider.notifier).setHighContrast(v),
          ),
        ]),
      ),
      AsyncBody(
        value: state,
        data: (s) => SectionCard(
          title: l.stepTruck,
          actions: [
            TextButton(onPressed: () => context.push('/driver/onboarding'), child: Text(l.edit)),
          ],
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusChip(verificationLabel(l, s.verification), statusColor(s.verification)),
            ),
            if (s.truck != null) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                PlateBadge(s.truck!['tractor_plate'] as String),
                const Icon(Icons.link, size: 16, color: Kvin.textMuted),
                PlateBadge(s.truck!['trailer_plate'] as String),
              ]),
              const SizedBox(height: 14),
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
