import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/storage.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../common/trip_data.dart';
import '../common/trip_widgets.dart';
import '../common/route_widgets.dart';
import 'close_dispute_dialog.dart';
import 'excel_io.dart';
import 'reports.dart';
import 'staff_shell.dart';
import 'staff_tones.dart';

const _xlsx = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// A-11, A-12: trip card for the dispatcher.
class StaffTripScreen extends ConsumerWidget {
  const StaffTripScreen({super.key, required this.tripId});
  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    Future<void> act(Future<void> Function() fn) async {
      await runAction(context, fn, success: l.saved);
      invalidateTrip(ref, tripId);
    }

    return AsyncBody(
      value: ref.watch(tripProvider(tripId)),
      onRetry: () => invalidateTrip(ref, tripId),
      data: (t) {
        if (t == null) return EmptyState(l.errNotFound);
        final status = t['status'] as String;
        final editable = !const {'closed', 'cancelled', 'disputed'}.contains(status);
        final prices = ref.watch(pricesEnabledProvider);
        final general = isGeneral(t);
        final unit = t['unit'] as String?;
        final routeAsync = ref.watch(tripRouteProvider(tripId));
        final route = routeAsync.value;
        final header = SectionCard(
              title: '${l.tripTitle('${t['order_number']}')} · ${t['tractor_plate'] ?? ''}',
              actions: [StaffTripChip(t)],
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                InfoRow(l.route, '${locName(t['origin_name'], lang)} ${context.arrow} ${locName(t['destination_name'], lang)}',
                    trailing: TextButton(
                      onPressed: () => context.go('/staff/orders/${t['order_id']}'),
                      child: Text(l.orderTitle('${t['order_number']}')),
                    )),
                InfoRow(l.driver, '${t['driver_name'] ?? ''} · ${fmtPhone(t['driver_phone'] as String?)}',
                    trailing: TextButton(
                      onPressed: () => context.go('/staff/drivers/${t['driver_id']}'),
                      child: Text(l.details),
                    )),
                InfoRow(l.truck, '${t['tractor_plate'] ?? ''} / ${t['trailer_plate'] ?? ''} · ${locName(t['body_name'], lang)} · '
                    '${fmtQty(l, asNum(t['capacity']), general ? unit : 'car', lang)}'),
                InfoRow(l.queueNoLabel, '${t['queue_no'] ?? ''}'),
                if (general) ...[
                  InfoRow(l.cargo, '${t['cargo_name'] ?? ''}'),
                  InfoRow(l.plan, fmtQty(l, asNum(t['planned_qty']), unit, lang)),
                  InfoRow(l.fact, t['loaded_qty'] == null ? '—' : fmtQty(l, asNum(t['loaded_qty']), unit, lang)),
                ] else
                  InfoRow(l.cars, '${t['cars_count']}'),
                if (t['seal_no'] != null) InfoRow(l.sealNo, t['seal_no'] as String),
                if (prices) InfoRow(l.tripRate, fmtMoney(asNum(t['rate']), lang)),
                InfoRow(l.updatedAgo(''),
                    '${whereNowLine(l, lang, t) ?? ago(l, parseTs(t['last_point_at']))}${t['last_battery'] != null ? ' · ${l.battery} ${t['last_battery']}%' : ''}'),
                if (t['client_decision'] != null)
                  InfoRow(l.acceptTrip, t['client_decision'] == 'accepted' ? l.decisionAccepted : l.decisionRejected),
                if (t['client_comment'] != null) InfoRow(l.comment, t['client_comment'] as String),
                if (t['dispute_resolution'] != null) InfoRow(l.resolution, t['dispute_resolution'] as String),
                if (t['cancel_reason'] != null) InfoRow(l.reason, t['cancel_reason'] as String),
                if (t['gps_suspect_at'] != null)
                  // S-7: a mock-location app or an impossible jump; staff look at the track and clear the mark
                  InfoRow(
                    l.gpsSuspect,
                    gpsSuspectText(l, t['gps_suspect_reason'] as String?),
                    trailing: TextButton(
                      onPressed: () => act(() async => rpc('staff_clear_gps_suspect', {'p_trip': tripId})),
                      child: Text(l.gpsChecked),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (status == 'disputed' || status == 'unloaded')
                    FilledButton.icon(
                      icon: const Icon(Icons.task_alt),
                      label: Text(l.closeTrip),
                      onPressed: () async {
                        if (status == 'disputed') {
                          // R-2: resolution + optional deduction
                          Map<String, dynamic>? params;
                          await runAction(context, () async => params = await closeDisputeDialog(context, tripId));
                          if (params == null) return;
                          await act(() async => rpc('staff_close_trip', params));
                          return;
                        }
                        final res = await promptText(context, l.closeTrip, required: false, hint: l.closedByDispatcher);
                        if (res == null) return;
                        await act(() async => rpc('staff_close_trip', {'p_trip': tripId, 'p_resolution': res}));
                      },
                    ),
                  if (editable)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.edit_note),
                      label: Text(l.manualStatus),
                      onPressed: () async {
                        final s = await showDialog<String>(
                          context: context,
                          builder: (c) => SimpleDialog(title: Text(l.manualStatus), children: [
                            for (final st in ['formed', 'to_loading', 'at_loading', 'in_transit', 'arrived', 'unloaded'])
                              SimpleDialogOption(onPressed: () => Navigator.pop(c, st), child: Text(tripStatusLabel(l, st))),
                          ]),
                        );
                        if (s == null || !context.mounted) return;
                        final note = await promptText(context, l.manualStatus, hint: l.enterReason);
                        if (note == null) return;
                        await act(() async =>
                            rpc('staff_set_trip_status', {'p_trip': tripId, 'p_status': s, 'p_note': note}));
                      },
                    ),
                  if (editable && prices)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.payments_outlined),
                      label: Text(l.tripRate),
                      onPressed: () async {
                        final v = await promptText(context, l.tripRate,
                            initial: '${t['rate'] ?? ''}', keyboard: TextInputType.number, maxLines: 1, required: false);
                        if (v == null) return;
                        await act(() async => rpc('staff_set_trip_rate',
                            {'p_trip': tripId, 'p_amount': v.isEmpty ? null : num.tryParse(v.replaceAll(' ', ''))}));
                      },
                    ),
                  if (const {'formed', 'to_loading', 'at_loading'}.contains(status))
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                      icon: const Icon(Icons.person_off),
                      label: Text(l.markNoShow),
                      onPressed: () async {
                        if (!await confirmDialog(context, l.markNoShow, text: l.bkNoShow, danger: true)) return;
                        await act(() async => rpc('staff_mark_no_show', {'p_trip': tripId}));
                      },
                    ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.picture_as_pdf),
                    label: Text(l.reportTrip),
                    onPressed: () => runAction(context, () async {
                      final data = (await rpc('staff_trip_report', {'p_trip': tripId}) as Map).cast<String, dynamic>();
                      Json? r;
                      try {
                        r = await ref.read(tripRouteProvider(tripId).future);
                      } catch (_) {
                        r = null; // report without the borders table rather than no report
                      }
                      final bytes = await Reports.trip(data, l, lang, route: r);
                      await saveBytes('trip_${t['order_number']}_${t['queue_no'] ?? ''}.pdf', bytes, 'application/pdf');
                    }),
                  ),
                  if (Reports.crossings(route).isNotEmpty)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.table_view),
                      label: Text(l.exportBorders),
                      onPressed: () => runAction(context, () async {
                        final bytes = ExcelIo.export(Reports.borderHeader(l), Reports.borderRows(route, lang));
                        await saveBytes('borders_${t['order_number']}_${t['tractor_plate'] ?? ''}.xlsx', bytes, _xlsx);
                      }),
                    ),
                ]),
              ]),
            );
        // A-3: scheme + timeline on the left, map + media on the right; stacked (scheme first) on narrow screens.
        final scheme = route == null
            ? null
            : SectionCard(title: l.route, child: RouteScheme(route: route));
        final map = Padding(
          padding: const EdgeInsets.all(12),
          child: route == null
              ? TripTrackMap(trip: t, height: 360)
              : RouteMap(route: route, height: 380, trackTripIds: [tripId]),
        );
        final media = SectionCard(title: '${l.videos} · ${l.waybillPhotos}', child: TripMediaList(tripId));
        final cars = general ? null : SectionCard(title: l.cars, child: TripCars(tripId));
        final timeline = SectionCard(title: l.timeline, child: TripTimeline(tripId));
        final notes = SectionCard(title: l.tripNotes, child: _TripNotes(tripId));
        return LayoutBuilder(builder: (context, c) {
          if (c.maxWidth < 1100) {
            return StaffPage(
              child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
                header,
                notes,
                ?scheme,
                map,
                media,
                ?cars,
                timeline,
              ]),
            );
          }
          return StaffPage(
            maxWidth: 1600,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 40),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Column(children: [header, notes, ?scheme, timeline])),
                Expanded(child: Column(children: [map, media, ?cars])),
              ]),
            ),
          );
        });
      },
    );
  }
}

final _tripNotesProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async =>
    rows(await sb.from('trip_notes').select('*, author:profiles(full_name)').eq('trip_id', id).order('created_at')));

/// Review P-8: staff notes on a trip ("the driver called: queue at the border"), seen by staff only.
class _TripNotes extends ConsumerWidget {
  const _TripNotes(this.tripId);
  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    return AsyncBody(
      value: ref.watch(_tripNotesProvider(tripId)),
      onRetry: () => ref.invalidate(_tripNotesProvider(tripId)),
      data: (list) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final n in list)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${fmtDateTime(parseTs(n['created_at']), lang)} · ${(n['author'] as Map?)?['full_name'] ?? ''}',
                  style: Theme.of(context).textTheme.bodySmall),
              Text('${n['body']}'),
            ]),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            icon: const Icon(Icons.add_comment_outlined),
            label: Text(l.addNote),
            onPressed: () async {
              final body = await promptText(context, l.addNote);
              if (body == null || !context.mounted) return;
              await runAction(context, () async => rpc('staff_add_trip_note', {'p_trip': tripId, 'p_body': body}));
              ref.invalidate(_tripNotesProvider(tripId));
            },
          ),
        ),
      ]),
    );
  }
}
