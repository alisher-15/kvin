import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/storage.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/trip_widgets.dart';
import 'excel_io.dart';
import 'orders_screen.dart';
import 'reports.dart';
import '../../core/theme.dart';

final staffOrderProvider = FutureProvider.autoDispose.family<Json?, String>((ref, id) async {
  return await sb.from('v_orders').select().eq('id', id).maybeSingle();
});

final staffOrderCarsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async {
  return rows(await sb
      .from('cars')
      .select('*, car_documents(*), trips(id, status, capacity, trucks(tractor_plate))')
      .eq('order_id', id)
      .order('seq'));
});

final staffOrderQueueProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async {
  return rows(await sb.from('v_queue').select().eq('order_id', id).order('created_at'));
});

final staffOrderTripsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async {
  return rows(await sb.from('v_trips').select().eq('order_id', id).order('queue_no'));
});

void _refreshOrder(WidgetRef ref, String id) {
  ref.invalidate(staffOrderProvider(id));
  ref.invalidate(staffOrderCarsProvider(id));
  ref.invalidate(staffOrderQueueProvider(id));
  ref.invalidate(staffOrderTripsProvider(id));
  ref.invalidate(staffOrdersProvider);
}

const _modifiableTrip = {'formed', 'to_loading', 'at_loading'};

/// A-4..A-9: order card with cars, queue and trips.
class StaffOrderScreen extends ConsumerWidget {
  const StaffOrderScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return AsyncBody(
      value: ref.watch(staffOrderProvider(orderId)),
      onRetry: () => _refreshOrder(ref, orderId),
      data: (o) {
        if (o == null) return EmptyState(l.errNotFound);
        return DefaultTabController(
          length: 3,
          initialIndex: o['status'] == 'draft' ? 0 : 1,
          child: NestedScrollView(
            headerSliverBuilder: (c, _) => [
              SliverToBoxAdapter(child: _Header(o: o)),
              SliverToBoxAdapter(
                child: TabBar(isScrollable: true, tabs: [
                  Tab(text: isGeneral(o) ? l.cargo : '${l.tabCars} (${o['cars_count']})'),
                  Tab(text: '${l.tabQueue} (${o['trips_count']}${(o['receipts_pending'] as num? ?? 0) > 0 ? ' · ${o['receipts_pending']}' : ''})'),
                  Tab(text: l.tabTrips),
                ]),
              ),
            ],
            body: TabBarView(children: [
              if (isGeneral(o)) _CargoTab(order: o) else _CarsTab(order: o),
              _QueueTab(order: o),
              _TripsTab(order: o),
            ]),
          ),
        );
      },
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.o});
  final Json o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    final id = o['id'] as String;
    final status = o['status'] as String;
    final closed = status == 'completed' || status == 'cancelled';
    final prices = ref.watch(pricesEnabledProvider);
    final general = isGeneral(o);
    final unit = o['unit'] as String?;
    final bodies = ref.watch(bodyTypesProvider).value ?? const [];
    Future<void> act(Future<void> Function() fn, {String? ok}) async {
      await runAction(context, fn, success: ok ?? l.saved);
      _refreshOrder(ref, id);
    }

    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                '№${o['number']} · ${locName(o['origin_name'], lang)} ${context.arrow} ${locName(o['destination_name'], lang)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            StatusChip(orderStatusLabel(l, status), statusColor(status)),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 18, runSpacing: 4, children: [
            Text('${l.client}: ${o['client_name'] ?? ''}'),
            Text('${l.manager}: ${o['manager_name'] ?? l.managerNone}'),
            Text('${l.loadingAt}: ${fmtDateTime(parseTs(o['loading_at']), lang)}'),
            Text(cargoLine(l, o, lang), style: const TextStyle(fontWeight: FontWeight.w600)),
            if (prices)
              Text('${general ? l.ratePerUnitOf(unitLabel(l, unit)) : l.ratePerCar}: '
                  '${fmtMoney(asNum(o['rate_per_unit']), lang, o['currency'] as String)}'),
            Text('${l.deposit}: ${fmtMoney(asNum(o['deposit_amount']), lang)}'),
            Text(general ? l.freeQty(fmtQty(l, asNum(o['free_capacity']), unit, lang)) : l.freePlaces('${o['free_capacity']}')),
            Text('${l.allowedBodies}: ${bodyNames(bodies, o['body_type_ids'] as List?, lang, l)}'),
            Text(l.reserveCount('${o['reserve_count']}')),
            if ((o['transit_countries'] as List?)?.isNotEmpty ?? false)
              Text('${l.transit}: ${(o['transit_countries'] as List).join(', ')}'),
            if (o['manual_distribution'] == true) StatusChip(l.manualMode, Kvin.money),
          ]),
          const SizedBox(height: 4),
          CargoBadges(o),
          if (o['cancel_reason'] != null) Text('${l.reason}: ${o['cancel_reason']}'),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (!closed)
              OutlinedButton.icon(
                icon: const Icon(Icons.edit),
                label: Text(l.edit),
                onPressed: () => context.go('/staff/orders/$id/edit'),
              ),
            if (status == 'draft')
              FilledButton.icon(
                icon: const Icon(Icons.campaign),
                label: Text(l.publish),
                onPressed: () => act(() async => rpc('staff_publish_order', {'p_order': id})),
              ),
            if (status == 'published' || status == 'staffed')
              OutlinedButton(
                onPressed: () => act(() async => rpc('staff_unpublish_order', {'p_order': id})),
                child: Text(l.unpublish),
              ),
            if (!closed)
              OutlinedButton.icon(
                icon: const Icon(Icons.event_repeat),
                label: Text(l.reschedule),
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                      context: context, firstDate: now, lastDate: now.add(const Duration(days: 365)), initialDate: now);
                  if (d == null || !context.mounted) return;
                  final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
                  final dt = DateTime(d.year, d.month, d.day, t?.hour ?? 9, t?.minute ?? 0);
                  await act(() async =>
                      rpc('staff_reschedule_order', {'p_order': id, 'p_loading_at': dt.toUtc().toIso8601String()}));
                },
              ),
            if (o['manual_distribution'] == true)
              OutlinedButton.icon(
                icon: const Icon(Icons.auto_mode),
                label: Text(l.resetDistribution),
                onPressed: () => act(() async => rpc('staff_reset_distribution', {'p_order': id})),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.copy_all_outlined),
              label: Text(l.copyOrder),
              onPressed: () => context.go('/staff/orders/new?copy=$id'),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(l.reportOrder),
              onPressed: () => runAction(context, () async {
                final data = (await rpc('staff_order_report', {'p_order': id}) as Map).cast<String, dynamic>();
                final bytes = await Reports.order(data, l, lang);
                await saveBytes('order_${o['number']}.pdf', bytes, 'application/pdf');
              }),
            ),
            if (!closed)
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                icon: const Icon(Icons.cancel),
                label: Text(l.cancelOrder),
                onPressed: () async {
                  final reason = await promptText(context, l.cancelOrder, hint: l.enterReason);
                  if (reason == null) return;
                  await act(() async => rpc('staff_cancel_order', {'p_order': id, 'p_reason': reason}));
                },
              ),
          ]),
        ]),
      ),
    );
  }
}

// ============================================================================ cars
class _CarsTab extends ConsumerWidget {
  const _CarsTab({required this.order});
  final Json order;

  String get id => order['id'] as String;

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    final files = await pickFiles(extensions: ['xlsx'], multiple: false);
    if (files.isEmpty || !context.mounted) return;
    List<Map<String, dynamic>> cars;
    try {
      cars = ExcelIo.parseCars(files.first.bytes);
    } catch (_) {
      if (context.mounted) showSnack(context, l.errValidation, error: true);
      return;
    }
    Map<String, dynamic> check;
    try {
      check = (await rpc('staff_import_cars', {'p_order': id, 'p_cars': cars, 'p_dry_run': true}) as Map)
          .cast<String, dynamic>();
    } catch (e) {
      if (context.mounted) await runAction(context, () async => throw e);
      return;
    }
    if (!context.mounted) return;
    final errors = (check['errors'] as List).cast<Map>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.importExcel),
        content: SizedBox(
          width: 460,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.importPreview('${check['count']}', '${errors.length}')),
            const SizedBox(height: 8),
            if (errors.isNotEmpty)
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final e in errors)
                    Text('#${e['row']} ${e['vin']}: ${e['error']}', style: TextStyle(color: Theme.of(c).colorScheme.error)),
                ]),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: errors.isEmpty ? () => Navigator.pop(c, true) : null, child: Text(l.confirm)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await runAction(context, () async => rpc('staff_import_cars', {'p_order': id, 'p_cars': cars}),
        success: l.importDone('${cars.length}'));
    _refreshOrder(ref, id);
  }

  Future<void> _addCar(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    final vin = await promptText(context, l.addCar, hint: l.vin, maxLines: 1);
    if (vin == null || !context.mounted) return;
    final details = await promptText(context, '${l.make} / ${l.model} / ${l.color}', required: false, maxLines: 1);
    final parts = (details ?? '').split('/').map((s) => s.trim()).toList();
    if (!context.mounted) return;
    await runAction(context, () async {
      await rpc('staff_import_cars', {
        'p_order': id,
        'p_cars': [
          {
            'vin': vin,
            'make': parts.isNotEmpty ? parts[0] : null,
            'model': parts.length > 1 ? parts[1] : null,
            'color': parts.length > 2 ? parts[2] : null,
          }
        ],
      }).then((r) {
        final errs = (r as Map)['errors'] as List;
        if (errs.isNotEmpty) throw Exception((errs.first as Map)['error']);
      });
    }, success: l.saved);
    _refreshOrder(ref, id);
  }

  /// Bulk upload: a file whose name starts with a VIN goes to that car.
  Future<void> _bulkDocs(BuildContext context, WidgetRef ref, List<Json> cars, {Json? only}) async {
    final l = context.l;
    final files = await pickFiles();
    if (files.isEmpty || !context.mounted) return;
    final unmatched = <String>[];
    await runAction(context, () async {
      for (final f in files) {
        final car = only ??
            cars.where((c) => f.name.toUpperCase().replaceAll(RegExp(r'\s'), '').startsWith(c['vin'] as String)).firstOrNull;
        if (car == null) {
          unmatched.add(f.name);
          continue;
        }
        final path = await uploadBytes('car-docs', '$id/${car['id']}/${newId()}.${extOf(f.name)}', f.bytes);
        await sb.from('car_documents').insert({'car_id': car['id'], 'title': f.name, 'storage_path': path});
      }
    }, success: unmatched.isEmpty ? l.saved : null);
    if (unmatched.isNotEmpty && context.mounted) showSnack(context, l.unmatchedFiles(unmatched.join(', ')), error: true);
    ref.invalidate(staffOrderCarsProvider(id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final closed = order['status'] == 'completed' || order['status'] == 'cancelled';
    final trips = ref.watch(staffOrderTripsProvider(id)).value ?? const [];
    final movable = trips.where((t) => _modifiableTrip.contains(t['status'])).toList();
    return AsyncBody(
      value: ref.watch(staffOrderCarsProvider(id)),
      onRetry: () => ref.invalidate(staffOrderCarsProvider(id)),
      data: (cars) => ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        if (!closed)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                  icon: const Icon(Icons.upload_file), label: Text(l.importExcel), onPressed: () => _import(context, ref)),
              OutlinedButton.icon(
                icon: const Icon(Icons.table_view),
                label: Text(l.downloadTemplate),
                onPressed: () => saveBytes('cars_template.xlsx', ExcelIo.carTemplate(),
                    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'),
              ),
              OutlinedButton.icon(icon: const Icon(Icons.add), label: Text(l.addCar), onPressed: () => _addCar(context, ref)),
              OutlinedButton.icon(
                icon: const Icon(Icons.attach_file),
                label: Text(l.uploadDocs),
                onPressed: () => _bulkDocs(context, ref, cars),
              ),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(l.bulkDocsHint, style: Theme.of(context).textTheme.bodySmall),
        ),
        if (cars.isEmpty) EmptyState(l.noData),
        for (final c in cars)
          Builder(builder: (context) {
            final trip = c['trips'] as Map?;
            final tripStatus = trip?['status'] as String?;
            final locked = tripStatus != null && !_modifiableTrip.contains(tripStatus) && tripStatus != 'cancelled';
            final docs = (c['car_documents'] as List? ?? const []).cast<Json>();
            return ExpansionTile(
              leading: CircleAvatar(child: Text('${c['seq']}')),
              title: Text('${c['vin']} · ${c['make'] ?? ''} ${c['model'] ?? ''} ${c['color'] ?? ''}'),
              subtitle: Text([
                trip == null ? l.unassignedLabel : '${l.truck}: ${(trip['trucks'] as Map?)?['tractor_plate'] ?? ''}',
                if (c['pinned'] == true) l.manualMode,
                '${l.carDocuments}: ${docs.length}',
              ].join(' · ')),
              trailing: locked
                  ? const Icon(Icons.lock_outline)
                  : PopupMenuButton<String>(
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'docs', child: Text(l.uploadDocs)),
                        for (final t in movable)
                          if (t['id'] != trip?['id'])
                            PopupMenuItem(value: 'move:${t['id']}', child: Text('${l.moveCar}: ${t['tractor_plate']}')),
                        PopupMenuItem(value: 'delete', child: Text(l.delete)),
                      ],
                      onSelected: (v) async {
                        if (v == 'docs') {
                          await _bulkDocs(context, ref, cars, only: c);
                        } else if (v == 'delete') {
                          if (!await confirmDialog(context, l.delete, text: c['vin'] as String, danger: true)) return;
                          if (!context.mounted) return;
                          await runAction(context, () async => sb.from('cars').delete().eq('id', c['id'] as String));
                          _refreshOrder(ref, id);
                        } else if (v.startsWith('move:')) {
                          await runAction(context,
                              () async => rpc('staff_move_car', {'p_car': c['id'], 'p_trip': v.substring(5)}));
                          _refreshOrder(ref, id);
                        }
                      },
                    ),
              children: [
                for (final d in docs)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.description_outlined),
                    title: Text(d['title'] as String? ?? ''),
                    onTap: () => openStorageFile(context, 'car-docs', d['storage_path'] as String),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await runAction(context, () async => sb.from('car_documents').delete().eq('id', d['id'] as String));
                        ref.invalidate(staffOrderCarsProvider(id));
                      },
                    ),
                  ),
              ],
            );
          }),
      ]),
    );
  }
}

// ============================================================================ queue
class _QueueTab extends ConsumerWidget {
  const _QueueTab({required this.order});
  final Json order;

  String get id => order['id'] as String;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return AsyncBody(
      value: ref.watch(staffOrderQueueProvider(id)),
      onRetry: () => ref.invalidate(staffOrderQueueProvider(id)),
      data: (all) {
        final queue = all.where((b) => const {'on_review', 'confirmed', 'completed'}.contains(b['status'])).toList()
          ..sort((a, b) => ((a['queue_no'] as num?) ?? 999).compareTo((b['queue_no'] as num?) ?? 999));
        final holds = all.where((b) => b['status'] == 'hold').toList();
        final reserve = all.where((b) => const {'reserve', 'reserve_offered'}.contains(b['status'])).toList()
          ..sort((a, b) => ((a['reserve_no'] as num?) ?? 0).compareTo((b['reserve_no'] as num?) ?? 0));
        final history = all.where((b) => !queue.contains(b) && !holds.contains(b) && !reserve.contains(b)).toList();
        final reorderable = queue.where((b) => b['status'] != 'completed').map((b) => b['id'] as String).toList();

        Future<void> move(String bookingId, int delta) async {
          final list = [...reorderable];
          final i = list.indexOf(bookingId);
          final j = i + delta;
          if (i < 0 || j < 0 || j >= list.length) return;
          list[i] = list[j];
          list[j] = bookingId;
          await runAction(context, () async => rpc('staff_reorder_queue', {'p_order': id, 'p_booking_ids': list}));
          _refreshOrder(ref, id);
        }

        if (all.isEmpty) return EmptyState(l.queueEmpty);
        return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          _sectionTitle(context, l.tabQueue),
          for (final b in queue) _BookingTile(b: b, orderId: id, order: order, onMove: move),
          if (holds.isNotEmpty) _sectionTitle(context, l.bkHold),
          for (final b in holds) _BookingTile(b: b, orderId: id, order: order),
          if (reserve.isNotEmpty) _sectionTitle(context, l.reserve),
          for (final b in reserve) _BookingTile(b: b, orderId: id, order: order),
          if (history.isNotEmpty) _sectionTitle(context, l.history),
          for (final b in history) _BookingTile(b: b, orderId: id, order: order),
        ]);
      },
    );
  }

  Widget _sectionTitle(BuildContext context, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(t, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _BookingTile extends ConsumerWidget {
  const _BookingTile({required this.b, required this.orderId, required this.order, this.onMove});
  final Json b;
  final String orderId;
  final Json order;
  bool get general => isGeneral(order);
  String? get unit => order['unit'] as String?;
  final Future<void> Function(String id, int delta)? onMove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    final s = b['status'] as String;
    final active = const {'hold', 'on_review', 'confirmed', 'reserve', 'reserve_offered'}.contains(s);
    Future<void> act(Future<void> Function() fn) async {
      await runAction(context, fn, success: l.saved);
      _refreshOrder(ref, orderId);
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(child: Text('${b['queue_no'] ?? b['reserve_no'] ?? '·'}')),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(
                  onTap: () => context.go('/staff/drivers/${b['driver_id']}'),
                  child: Text('${b['driver_name'] ?? ''} · ${fmtPhone(b['driver_phone'] as String?)}',
                      style: Theme.of(context).textTheme.titleSmall),
                ),
                Text('${b['tractor_plate'] ?? ''} / ${b['trailer_plate'] ?? ''} · ${locName(b['body_name'], lang)} · '
                    '${fmtQty(l, asNum(b['capacity']), unit, lang)}'
                    '${b['trip_id'] == null ? '' : general ? ' · ${l.plan}: ${fmtNum(asNum(b['planned_qty']), lang)}' : ' · ${l.carsCount('${b['cars_count']}')}'}'),
                if (b['trip_id'] != null && !general && (b['cars_count'] as num? ?? 0) == 0 &&
                    const {'formed', 'to_loading', 'at_loading'}.contains(b['trip_status']))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: StatusChip(l.noCarsWarning, Theme.of(context).colorScheme.error),
                  ),
                if (b['receipt_uploaded_at'] != null)
                  Text('${l.receipt}: ${fmtDateTime(parseTs(b['receipt_uploaded_at']), lang)}',
                      style: Theme.of(context).textTheme.bodySmall),
                if (s == 'hold' && b['hold_expires_at'] != null)
                  Text(l.holdUntil(fmtDateTime(parseTs(b['hold_expires_at']), lang)),
                      style: Theme.of(context).textTheme.bodySmall),
                if (s == 'reserve_offered' && b['offer_expires_at'] != null)
                  Text(l.offerUntil(fmtDateTime(parseTs(b['offer_expires_at']), lang)),
                      style: Theme.of(context).textTheme.bodySmall),
                if (b['cancel_reason'] != null || b['reject_reason'] != null)
                  Text('${l.reason}: ${b['reject_reason'] ?? b['cancel_reason']}',
                      style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              StatusChip(bookingStatusLabel(l, s, staff: true), statusColor(s)),
              if (b['deposit_status'] != null) ...[
                const SizedBox(height: 4),
                StatusChip('${l.deposit}: ${depositStatusLabel(l, b['deposit_status'] as String?)}',
                    statusColor(b['deposit_status'] as String?)),
              ],
            ]),
          ]),
          Row(children: [
          Expanded(child: Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (b['receipt_path'] != null)
              TextButton.icon(
                icon: const Icon(Icons.receipt),
                label: Text(l.receipt),
                onPressed: () => openStorageFile(context, 'receipts', b['receipt_path'] as String),
              ),
            if (s == 'on_review') ...[
              FilledButton.tonalIcon(
                icon: const Icon(Icons.check),
                label: Text(l.confirmReceipt),
                onPressed: () => act(() async => rpc('staff_review_receipt', {'p_booking': b['id'], 'p_approve': true})),
              ),
              TextButton.icon(
                icon: const Icon(Icons.close),
                label: Text(l.rejectReceipt),
                onPressed: () async {
                  final reason = await promptText(context, l.rejectReceipt, hint: l.enterReason);
                  if (reason == null) return;
                  await act(() async =>
                      rpc('staff_review_receipt', {'p_booking': b['id'], 'p_approve': false, 'p_reason': reason}));
                },
              ),
            ],
            if (onMove != null && s != 'completed') ...[
              IconButton(tooltip: l.moveUp, icon: const Icon(Icons.arrow_upward), onPressed: () => onMove!(b['id'] as String, -1)),
              IconButton(
                  tooltip: l.moveDown, icon: const Icon(Icons.arrow_downward), onPressed: () => onMove!(b['id'] as String, 1)),
            ],
            if (b['trip_id'] != null)
              TextButton.icon(
                icon: const Icon(Icons.local_shipping_outlined),
                label: Text(tripStatusLabel(l, b['trip_status'] as String?)),
                onPressed: () => context.go('/staff/trips/${b['trip_id']}'),
              ),
          ])),
            // Destructive action lives behind "⋯", away from the routine ones (Apple: Agency).
            if (active)
              PopupMenuButton<String>(
                tooltip: l.removeBooking,
                icon: const Icon(Icons.more_horiz),
                onSelected: (_) async {
                  final reason = await promptText(context, l.removeBooking, hint: l.enterReason);
                  if (reason == null) return;
                  await act(() async => rpc('staff_remove_booking', {'p_booking': b['id'], 'p_reason': reason}));
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'remove',
                    child: Row(children: [
                      const Icon(Icons.person_remove, color: Kvin.danger, size: 20),
                      const SizedBox(width: 12),
                      Text(l.removeBooking, style: const TextStyle(color: Kvin.danger)),
                    ]),
                  ),
                ],
              ),
          ]),
        ]),
      ),
    );
  }
}

// ============================================================================ trips
class _TripsTab extends ConsumerWidget {
  const _TripsTab({required this.order});
  final Json order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    final id = order['id'] as String;
    final prices = ref.watch(pricesEnabledProvider);
    return AsyncBody(
      value: ref.watch(staffOrderTripsProvider(id)),
      onRetry: () => ref.invalidate(staffOrderTripsProvider(id)),
      data: (trips) => trips.isEmpty
          ? EmptyState(l.noTrip)
          : ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              for (final t in trips)
                ListTile(
                  leading: CircleAvatar(child: Text('${t['queue_no'] ?? ''}')),
                  title: Text('${t['tractor_plate'] ?? ''} · ${t['driver_name'] ?? ''}'),
                  subtitle: Text([
                    tripLoadLine(l, t, lang),
                    if (prices) '${l.rate}: ${fmtMoney(asNum(t['rate']), lang)}',
                    ?updatedLine(l, parseTs(t['last_point_at'])),
                  ].join(' · ')),
                  trailing: !isGeneral(t) && (t['cars_count'] as num? ?? 0) == 0 && _modifiableTrip.contains(t['status'])
                      ? StatusChip(l.noCarsWarning, Theme.of(context).colorScheme.error)
                      : TripStatusChip(t['status'] as String?),
                  onTap: () => context.go('/staff/trips/${t['id']}'),
                ),
            ]),
    );
  }
}

// ============================================================================ general cargo: card + plan by truck
class _CargoTab extends ConsumerWidget {
  const _CargoTab({required this.order});
  final Json order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    final id = order['id'] as String;
    final unit = order['unit'] as String?;
    final bodies = ref.watch(bodyTypesProvider).value ?? const [];
    final total = asNum(order['quantity']) ?? 0;
    return AsyncBody(
      value: ref.watch(staffOrderTripsProvider(id)),
      onRetry: () => ref.invalidate(staffOrderTripsProvider(id)),
      data: (all) {
        final trips = all.where((t) => t['status'] != 'cancelled').toList()
          ..sort((a, b) => ((a['queue_no'] as num?) ?? 999).compareTo((b['queue_no'] as num?) ?? 999));
        final planned = trips.fold<num>(0, (a, t) => a + (asNum(t['loaded_qty']) ?? asNum(t['planned_qty']) ?? 0));
        final left = total - planned;
        return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          SectionCard(
            title: l.cargo,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              InfoRow(l.cargoName, order['cargo_name'] as String? ?? '—'),
              InfoRow(l.quantity, fmtQty(l, total, unit, lang)),
              if (order['cargo_weight_t'] != null) InfoRow(l.cargoWeight, fmtNum(asNum(order['cargo_weight_t']), lang)),
              if (order['cargo_volume_m3'] != null) InfoRow(l.cargoVolume, fmtNum(asNum(order['cargo_volume_m3']), lang)),
              InfoRow(l.allowedBodies, bodyNames(bodies, order['body_type_ids'] as List?, lang, l)),
              if (tempLine(l, order) != null) InfoRow(l.temperature, tempLine(l, order)!),
              if (order['dangerous'] == true) InfoRow(l.dangerous, '⚠'),
            ]),
          ),
          SectionCard(
            title: l.planByTruck,
            child: trips.isEmpty
                ? Text(l.noTrip)
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columnSpacing: 18,
                        columns: [
                          const DataColumn(label: Text('#')),
                          DataColumn(label: Text(l.truck)),
                          DataColumn(label: Text(l.driver)),
                          DataColumn(label: Text(l.capacityGeneric), numeric: true),
                          DataColumn(label: Text(l.plan), numeric: true),
                          DataColumn(label: Text(l.fact), numeric: true),
                          DataColumn(label: Text(l.status)),
                          const DataColumn(label: SizedBox.shrink()),
                        ],
                        rows: [
                          for (final t in trips)
                            DataRow(cells: [
                              DataCell(Text('${t['queue_no'] ?? ''}')),
                              DataCell(Text('${t['tractor_plate'] ?? ''}'),
                                  onTap: () => context.go('/staff/trips/${t['id']}')),
                              DataCell(Text('${t['driver_name'] ?? ''}')),
                              DataCell(Text(fmtNum(asNum(t['capacity']), lang))),
                              DataCell(Text(fmtNum(asNum(t['planned_qty']), lang))),
                              DataCell(Text(t['loaded_qty'] == null ? '—' : fmtNum(asNum(t['loaded_qty']), lang))),
                              DataCell(TripStatusChip(t['status'] as String?)),
                              DataCell(_modifiableTrip.contains(t['status'])
                                  ? IconButton(
                                      tooltip: l.editPlan,
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () async {
                                        final v = await promptText(context, '${l.editPlan} · ${t['tractor_plate'] ?? ''}',
                                            initial: fmtNum(asNum(t['planned_qty']), 'en').replaceAll(',', ''),
                                            hint: '≤ ${fmtQty(l, asNum(t['capacity']), unit, lang)}',
                                            keyboard: const TextInputType.numberWithOptions(decimal: true),
                                            maxLines: 1);
                                        final qty = num.tryParse((v ?? '').replaceAll(' ', '').replaceAll(',', '.'));
                                        if (qty == null || !context.mounted) return;
                                        await runAction(context,
                                            () async => rpc('staff_set_trip_plan', {'p_trip': t['id'], 'p_qty': qty}),
                                            success: l.saved);
                                        _refreshOrder(ref, id);
                                      },
                                    )
                                  : const Icon(Icons.lock_outline, size: 18)),
                            ]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(spacing: 16, children: [
                      Text('${l.plan}: ${l.progressQty(fmtNum(planned, lang), fmtQty(l, total, unit, lang))}',
                          style: Theme.of(context).textTheme.titleSmall),
                      if (left > 0)
                        Text(l.planLeft(fmtQty(l, left, unit, lang)),
                            style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ]),
                  ]),
          ),
        ]);
      },
    );
  }
}
