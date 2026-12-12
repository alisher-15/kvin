import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'driver_data.dart';

/// D-5 / D-6: order details, take the order (first come) or book (30-minute hold) / join the reserve (queue mode).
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
    final current = feed.value?.where((x) => x['id'] == orderId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: number == null ? null : Text(l.orderTitle('$number'))),
      bottomNavigationBar: current == null || !verified ? null : _actionBar(context, ref, current),
      body: AsyncBody(
        value: feed,
        onRetry: () => ref.invalidate(feedProvider),
        data: (orders) {
          final o = orders.where((x) => x['id'] == orderId).firstOrNull;
          if (o == null) return EmptyState(l.errOrderNotOpen);
          final free = asNum(o['free_capacity']) ?? 0;
          final firstCome = isFirstCome(ref.watch(settingsProvider).value ?? const {});
          final general = isGeneral(o);
          final unit = general ? o['unit'] as String? : 'car';
          final bodies = ref.watch(bodyTypesProvider).value ?? const <Json>[];
          final myStatus = o['my_booking_status'] as String?;
          final engaged = myStatus != null && activeBookingStatuses.contains(myStatus);
          final rate = o['rate_per_unit'];
          return ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
            SectionCard(
              highlight: engaged,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text('№${o['number']} · ${fmtDateTime(parseTs(o['loading_at']), lang)}',
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(color: Kvin.textMuted, fontFeatures: Kvin.tabular)),
                  ),
                  StatusChip(orderStatusLabel(l, o['status'] as String?), toneColor(orderTone('driver', o['status'] as String?))),
                ]),
                const SizedBox(height: 10),
                Text('${locName(o['origin_name'], lang)} ${context.arrow} ${locName(o['destination_name'], lang)}',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.15)),
                if (o['my_capacity'] != null) ...[
                  const SizedBox(height: 6),
                  Text(l.truckTakes(fmtQty(l, asNum(o['my_capacity']), unit, lang)),
                      style: const TextStyle(color: Kvin.goldLight)),
                ],
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 14),
                Row(children: [
                  if (rate != null)
                    Expanded(
                      child: MoneyFact(
                          label: general ? l.ratePerUnitOf(unitLabel(l, unit)) : l.ratePerCar,
                          value: fmtMoney(asNum(rate), lang, o['currency'] as String),
                          accent: true),
                    ),
                  Expanded(child: MoneyFact(label: l.deposit, value: fmtMoney(asNum(o['deposit_amount']), lang))),
                ]),
              ]),
            ),
            SectionCard(
              title: l.cargo,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (general) ...[
                  InfoRow(l.cargo, '${o['cargo_name'] ?? ''}'),
                  InfoRow(l.quantity, fmtQty(l, asNum(o['quantity']), unit, lang)),
                  if (o['cargo_weight_t'] != null) InfoRow(l.cargoWeight, fmtNum(asNum(o['cargo_weight_t']), lang)),
                  if (o['cargo_volume_m3'] != null) InfoRow(l.cargoVolume, fmtNum(asNum(o['cargo_volume_m3']), lang)),
                ] else
                  InfoRow(l.cars, '${o['cars_count']}'),
                InfoRow(l.allowedBodies, bodyNames(bodies, o['body_type_ids'] as List?, lang, l)),
                InfoRow(l.transit, ((o['transit_countries'] as List?) ?? const []).join(', ').ifEmpty('—')),
                InfoRow(general ? l.freeQtyLabel : l.freePlacesLabel,
                    free > 0 ? fmtQty(l, free, unit, lang) : (firstCome ? l.orderTaken : l.onlyReserve)),
                if (!firstCome) InfoRow(l.reserve, '${o['reserve_count']}'),
                const SizedBox(height: 6),
                CargoBadges(o),
              ]),
            ),
            if (!verified)
              SectionCard(
                child: Row(children: [
                  const Icon(Icons.info_outline, color: Kvin.warning),
                  const SizedBox(width: 12),
                  Expanded(child: Text(l.completeVerification)),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

Widget? _actionBar(BuildContext context, WidgetRef ref, Json o) {
  final l = context.l;
  final free = asNum(o['free_capacity']) ?? 0;
  final myStatus = o['my_booking_status'] as String?;
  if (myStatus != null && activeBookingStatuses.contains(myStatus)) {
    return BottomActionBar(
      tonal: true,
      label: bookingStatusLabel(l, myStatus),
      onPressed: () => context.push('/driver/booking/${o['my_booking_id']}'),
    );
  }
  final settings = ref.watch(settingsProvider).value ?? const {};
  final firstCome = isFirstCome(settings);
  // First come: no reserve. A taken order has no action; the server refuses anyway.
  if (firstCome && free <= 0) return null;

  Future<void> take() async {
    String? bookingId;
    final ok = await runAction(context, () async {
      bookingId = await rpc(free > 0 ? 'driver_book' : 'driver_join_reserve', {'p_order': o['id']}) as String;
    });
    ref.invalidate(feedProvider);
    ref.invalidate(myBookingsProvider);
    if (ok && context.mounted) context.pushReplacement('/driver/booking/$bookingId');
  }

  if (firstCome) {
    // V-3: the conditions stay on screen right above the button; holding the button is the
    // confirmation (no dialog to read through and dismiss).
    final lang = context.lang;
    final t = Theme.of(context).textTheme;
    Widget cond(IconData icon, String text, {Color? color}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: color ?? secondaryText(context)),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: t.bodyMedium?.copyWith(color: color ?? Kvin.text))),
          ]),
        );
    return DecoratedBox(
      decoration: const BoxDecoration(color: Kvin.black, border: Border(top: BorderSide(color: Kvin.hairline))),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          cond(Icons.account_balance_wallet_outlined, l.trkCondDeposit(fmtMoney(asNum(o['deposit_amount']), lang))),
          cond(Icons.timer_outlined, l.trkCondTime('${settings['hold_minutes'] ?? 30}')),
          cond(Icons.warning_amber_rounded, l.trkCondForfeit, color: Kvin.warning),
          const SizedBox(height: 4),
          HoldToConfirmButton(label: l.trkHoldToAccept, hint: l.trkHoldHint, onConfirmed: take),
        ]),
      ),
    );
  }
  return BottomActionBar(
    label: free > 0 ? l.bookAction : l.joinReserve,
    icon: free > 0 ? Icons.how_to_reg : Icons.hourglass_top,
    onPressed: () async {
      HapticFeedback.mediumImpact();
      await take();
    },
  );
}

extension on String {
  String ifEmpty(String v) => isEmpty ? v : this;
}
