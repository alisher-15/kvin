import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/storage.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import 'excel_io.dart';
import 'staff_tones.dart';

final depositsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, filter) async {
  var q = sb.from('v_deposits').select();
  if (filter != 'all') q = q.eq('status', filter);
  return rows(await q.order('updated_at', ascending: false).limit(500));
});

final payoutsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, filter) async {
  var q = sb.from('v_payouts').select();
  if (filter != 'all') q = q.eq('status', filter);
  return rows(await q.order('created_at', ascending: false).limit(500));
});

const _xlsx = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// A-13 / A-14: deposits registry (refunds) and payouts (BR-18..BR-21, BR-32).
class StaffFinanceScreen extends StatelessWidget {
  const StaffFinanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        TabBar(tabs: [Tab(text: l.deposits), Tab(text: l.payouts)]),
        const Expanded(child: TabBarView(children: [_Deposits(), _Payouts()])),
      ]),
    );
  }
}

class _Deposits extends ConsumerStatefulWidget {
  const _Deposits();

  @override
  ConsumerState<_Deposits> createState() => _DepositsState();
}

class _DepositsState extends ConsumerState<_Deposits> {
  String _filter = 'to_refund';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final filters = ['to_refund', 'pending', 'confirmed', 'refunded', 'forfeited', 'settled', 'all'];
    final data = ref.watch(depositsProvider(_filter));
    return Column(children: [
      _FilterBar(
        filters: {for (final f in filters) f: f == 'all' ? l.all : depositStatusLabel(l, f)},
        selected: _filter,
        onSelected: (f) => setState(() => _filter = f),
        onExport: data.value == null
            ? null
            : () => saveBytes(
                'deposits.xlsx',
                ExcelIo.export([l.orderTitle(''), l.driver, l.phone, l.sum, l.status, l.when, l.comment], [
                  for (final d in data.value!)
                    [d['order_number'], d['driver_name'], fmtPhone(d['driver_phone'] as String?), asNum(d['amount']),
                      depositStatusLabel(l, d['status'] as String?), fmtDateTime(parseTs(d['updated_at']), lang), d['comment']],
                ]),
                _xlsx),
      ),
      Expanded(
        child: AsyncBody(
          value: data,
          onRetry: () => ref.invalidate(depositsProvider(_filter)),
          data: (list) => list.isEmpty
              ? EmptyState(l.noData)
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (c, i) {
                    final d = list[i];
                    final s = d['status'] as String?;
                    return RowTile(
                      title: Text('№${d['order_number']} · ${d['driver_name'] ?? ''} · ${fmtPhone(d['driver_phone'] as String?)}'),
                      subtitle: Text('${fmtMoney(asNum(d['amount']), lang)} · ${bookingStatusLabel(l, d['booking_status'] as String?, staff: true)}'
                          '${d['cancel_reason'] != null ? ' · ${d['cancel_reason']}' : ''}'
                          '${d['comment'] != null ? ' · ${d['comment']}' : ''}'),
                      trailing: s == 'to_refund'
                          ? FilledButton.tonal(
                              onPressed: () async {
                                final comment = await promptText(context, l.markRefunded, required: false);
                                if (comment == null || !context.mounted) return;
                                await runAction(context,
                                    () async => rpc('staff_mark_deposit_refunded', {'p_deposit': d['id'], 'p_comment': comment}),
                                    success: l.saved);
                                ref.invalidate(depositsProvider);
                              },
                              child: Text(l.markRefunded),
                            )
                          : StatusChip(depositStatusLabel(l, s), toneColor(staffDepositTone(s))),
                      onTap: () => context.go('/staff/orders/${d['order_id']}'),
                    );
                  },
                ),
        ),
      ),
    ]);
  }
}

class _Payouts extends ConsumerStatefulWidget {
  const _Payouts();

  @override
  ConsumerState<_Payouts> createState() => _PayoutsState();
}

class _PayoutsState extends ConsumerState<_Payouts> {
  String _filter = 'to_pay';
  // Review P-7: payouts ticked for one bank registry, marked paid in one go.
  final _picked = <String>{};

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final data = ref.watch(payoutsProvider(_filter));
    final prices = ref.watch(pricesEnabledProvider);
    return Column(children: [
      _FilterBar(
        filters: {'to_pay': l.payoutToPay, 'paid': l.payoutPaid, 'all': l.all},
        selected: _filter,
        onSelected: (f) => setState(() {
          _filter = f;
          _picked.clear();
        }),
        onExport: data.value == null
            ? null
            : () => saveBytes(
                'payouts.xlsx',
                ExcelIo.export([
                  l.orderTitle(''), l.driver, l.phone, l.truck, if (prices) l.rate, l.deposit, l.deduction,
                  l.deductionReason, if (prices) l.total,
                  l.status, l.when
                ], [
                  for (final p in data.value!.where((p) => _picked.isEmpty || _picked.contains(p['id'])))
                    [p['order_number'], p['driver_name'], fmtPhone(p['driver_phone'] as String?), p['tractor_plate'],
                      if (prices) asNum(p['rate_amount']), asNum(p['deposit_amount']), asNum(p['deduction_amount']),
                      p['deduction_reason'], if (prices) asNum(p['total']),
                      _payoutLabel(l, p, prices), fmtDateTime(parseTs(p['paid_at']), lang)],
                ]),
                _xlsx),
      ),
      if (_picked.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Row(children: [
            Expanded(child: Text(l.pickedCount('${_picked.length}'))),
            TextButton(onPressed: () => setState(_picked.clear), child: Text(l.cancel)),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                final comment = await promptText(context, prices ? l.markPaid : l.markSettled, required: false);
                if (comment == null || !context.mounted) return;
                final ok = await runAction(context,
                    () async => rpc('staff_mark_payouts', {'p_payouts': _picked.toList(), 'p_comment': comment}),
                    success: l.saved);
                if (ok) setState(_picked.clear);
                ref.invalidate(payoutsProvider);
              },
              child: Text(prices ? l.markPaid : l.markSettled),
            ),
          ]),
        ),
      Expanded(
        child: AsyncBody(
          value: data,
          onRetry: () => ref.invalidate(payoutsProvider(_filter)),
          data: (list) => list.isEmpty
              ? EmptyState(l.noData)
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (c, i) {
                    final p = list[i];
                    final id = p['id'] as String;
                    return RowTile(
                      leading: p['status'] == 'to_pay'
                          ? Checkbox(
                              value: _picked.contains(id),
                              onChanged: (v) => setState(() => v == true ? _picked.add(id) : _picked.remove(id)),
                            )
                          : null,
                      title: Text('№${p['order_number']} · ${p['driver_name'] ?? ''} · ${p['tractor_plate'] ?? ''}'),
                      subtitle: Text((prices && p['rate_amount'] != null
                              ? '${l.rate} ${fmtMoney(asNum(p['rate_amount']), lang)} + ${l.deposit} '
                                  '${fmtMoney(asNum(p['deposit_amount']), lang)} = ${fmtMoney(asNum(p['total']), lang)}'
                              : '${l.deposit} ${fmtMoney(asNum(p['deposit_amount']), lang)}') +
                          ((asNum(p['deduction_amount']) ?? 0) > 0
                              ? ' · ${l.deduction} −${fmtMoney(asNum(p['deduction_amount']), lang)} (${p['deduction_reason']})'
                              : '') +
                          (p['comment'] != null ? ' · ${p['comment']}' : '')),
                      trailing: p['status'] == 'to_pay'
                          ? FilledButton.tonal(
                              onPressed: () async {
                                final comment = await promptText(context, prices ? l.markPaid : l.markSettled, required: false);
                                if (comment == null || !context.mounted) return;
                                await runAction(context,
                                    () async => rpc(prices ? 'staff_mark_payout_paid' : 'staff_mark_payout_settled',
                                        {'p_payout': p['id'], 'p_comment': comment}),
                                    success: l.saved);
                                ref.invalidate(payoutsProvider);
                              },
                              child: Text(prices ? l.markPaid : l.markSettled),
                            )
                          : StatusChip(_payoutLabel(l, p, prices), toneColor(staffPayoutTone(p['status'] as String?))),
                      onTap: () => context.go('/staff/trips/${p['trip_id']}'),
                    );
                  },
                ),
        ),
      ),
    ]);
  }
}

/// "Paid" with sums on; "Settled" for payouts settled without an amount (BR-43).
String _payoutLabel(L l, Map p, bool prices) =>
    p['status'] == 'paid' && (p['settled_at'] != null || !prices) ? l.payoutSettled : payoutStatusLabel(l, p['status'] as String?);

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.filters, required this.selected, required this.onSelected, this.onExport});
  final Map<String, String> filters;
  final String selected;
  final ValueChanged<String> onSelected;
  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final e in filters.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(label: Text(e.value), selected: selected == e.key, onSelected: (_) => onSelected(e.key)),
                  ),
              ]),
            ),
          ),
          IconButton(tooltip: context.l.exportExcel, icon: const Icon(Icons.download), onPressed: onExport),
        ]),
      );
}
