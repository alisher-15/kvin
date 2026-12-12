import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../common/trip_data.dart';
import '../common/trip_widgets.dart';
import '../staff/reports.dart';
import 'client_order_screen.dart';

/// Review C-2: the approximate arrival time, only while the truck is on the road (and the setting is on).
final tripEtaProvider = FutureProvider.autoDispose.family<Json?, String>((ref, id) async {
  final r = await rpc('trip_eta', {'p_trip': id});
  return r == null ? null : (r as Map).cast<String, dynamic>();
});

/// C-4..C-6: trip details, videos, documents and acceptance of the whole trip (BR-29).
class ClientTripScreen extends ConsumerStatefulWidget {
  const ClientTripScreen({super.key, required this.tripId});
  final String tripId;

  @override
  ConsumerState<ClientTripScreen> createState() => _ClientTripScreenState();
}

class _ClientTripScreenState extends ConsumerState<ClientTripScreen> {
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _channel = sb
        .channel('trip-${widget.tripId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'trips',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: widget.tripId),
          callback: (_) {
            invalidateTrip(ref, widget.tripId);
            ref.invalidate(tripEtaProvider(widget.tripId));
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (_channel != null) sb.removeChannel(_channel!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final trip = ref.watch(tripProvider(widget.tripId));
    return Scaffold(
      appBar: AppBar(title: Text(l.tripTitle('${trip.value?['order_number'] ?? ''}')), actions: [
        // Review C-5: the client downloads the trip report themselves.
        IconButton(
          tooltip: l.reportTrip,
          icon: const Icon(Icons.picture_as_pdf),
          onPressed: trip.value == null
              ? null
              : () => runAction(context, () async {
                    final data = (await rpc('client_trip_report', {'p_trip': widget.tripId}) as Map).cast<String, dynamic>();
                    final bytes = await Reports.trip(data, l, lang);
                    await saveBytes('trip_${trip.value?['order_number'] ?? ''}.pdf', bytes, 'application/pdf');
                  }),
        ),
      ]),
      body: RefreshIndicator(
        onRefresh: () async => invalidateTrip(ref, widget.tripId),
        child: AsyncBody(
          value: trip,
          onRetry: () => invalidateTrip(ref, widget.tripId),
          data: (t) {
            if (t == null) return EmptyState(l.errNotFound);
            return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
              Padding(padding: const EdgeInsets.all(12), child: TripTrackMap(trip: t)),
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    TripStatusChip(t['status'] as String?),
                    const Spacer(),
                    if (updatedLine(l, parseTs(t['last_point_at'])) case final u?)
                      Text(u, style: const TextStyle(color: Kvin.textMuted, fontSize: 12)),
                  ]),
                  const SizedBox(height: 10),
                  Text('${locName(t['origin_name'], lang)} ${context.arrow} ${locName(t['destination_name'], lang)}',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.15)),
                  if (t['tractor_plate'] != null) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      PlateBadge(t['tractor_plate'] as String),
                      if (t['trailer_plate'] != null) ...[
                        const Icon(Icons.link, size: 16, color: Kvin.textMuted),
                        PlateBadge(t['trailer_plate'] as String),
                      ],
                    ]),
                  ],
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),
                  InfoRow(l.driver, t['driver_name'] as String? ?? '—',
                      trailing: t['driver_phone'] == null
                          ? null
                          : IconButton(
                              tooltip: l.driver,
                              color: Kvin.goldLight,
                              icon: const Icon(Icons.call),
                              onPressed: () => callPhone(t['driver_phone'] as String),
                            )),
                  if (isGeneral(t)) ...[
                    InfoRow(l.cargo, '${t['cargo_name'] ?? ''}'),
                    InfoRow(t['loaded_qty'] != null ? l.fact : l.plan,
                        fmtQty(l, asNum(t['loaded_qty']) ?? asNum(t['planned_qty']), t['unit'] as String?, lang)),
                  ] else
                    InfoRow(l.cars, '${t['cars_count']}'),
                  if (t['seal_no'] != null) InfoRow(l.sealNo, t['seal_no'] as String),
                  if (t['status'] == 'in_transit')
                    if (ref.watch(tripEtaProvider(widget.tripId)).value case final eta?)
                      InfoRow(l.etaLabel,
                          '${l.etaApprox(fmtDateTime(parseTs(eta['eta']), lang))} · ${l.kmLeft('${(asNum(eta['km_left']) ?? 0).round()}')}'),
                  if (t['client_decision'] != null)
                    InfoRow(l.status, t['client_decision'] == 'accepted' ? l.decisionAccepted : l.decisionRejected),
                  if (t['client_comment'] != null) InfoRow(l.comment, t['client_comment'] as String),
                  if (t['dispute_resolution'] != null) InfoRow(l.resolution, t['dispute_resolution'] as String),
                ]),
              ),
              if (t['status'] == 'unloaded') _AcceptancePanel(trip: t),
              SectionCard(title: '${l.videos} · ${l.waybillPhotos}', child: TripMediaList(widget.tripId)),
              if (!isGeneral(t)) SectionCard(title: l.cars, child: TripCars(widget.tripId)),
              SectionCard(title: l.timeline, child: TripTimeline(widget.tripId)),
            ]);
          },
        ),
      ),
    );
  }
}

class _AcceptancePanel extends ConsumerWidget {
  const _AcceptancePanel({required this.trip});
  final Json trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final id = trip['id'] as String;
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l.waitingAcceptance, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.report_problem_outlined),
                label: Text(l.rejectTrip),
                onPressed: () async {
                  final ok = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => _RejectSheet(tripId: id),
                  );
                  if (ok == true) {
                    invalidateTrip(ref, id);
                    ref.invalidate(orderTripsProvider(trip['order_id'] as String));
                  }
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.check_circle_outline),
                label: Text(l.acceptTrip),
                onPressed: () async {
                  if (!await confirmDialog(context, l.acceptTrip, text: l.acceptConfirm)) return;
                  if (!context.mounted) return;
                  await runAction(context, () async => rpc('client_decide_trip', {'p_trip': id, 'p_accept': true}),
                      success: l.decisionAccepted);
                  invalidateTrip(ref, id);
                  ref.invalidate(orderTripsProvider(trip['order_id'] as String));
                },
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _RejectSheet extends StatefulWidget {
  const _RejectSheet({required this.tripId});
  final String tripId;

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  final _comment = TextEditingController();
  final _photos = <LocalFile>[];
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l.rejectTrip, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        TextField(
          controller: _comment,
          maxLines: 4,
          decoration: InputDecoration(labelText: l.comment, hintText: l.rejectHint),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final p in _photos)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(p.bytes, width: 64, height: 64, fit: BoxFit.cover),
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(l.addPhotos),
            onPressed: () async {
              final x = await ImagePicker().pickMultiImage(imageQuality: 75, maxWidth: 2000);
              for (final f in x) {
                _photos.add(LocalFile(f.name, await f.readAsBytes()));
              }
              setState(() {});
            },
          ),
        ]),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
          onPressed: _busy
              ? null
              : () async {
                  if (_comment.text.trim().isEmpty) {
                    showSnack(context, l.errCommentRequired, error: true);
                    return;
                  }
                  setState(() => _busy = true);
                  final ok = await runAction(context, () async {
                    final paths = <String>[];
                    for (final p in _photos) {
                      paths.add(await uploadBytes(
                          'trip-media', '${widget.tripId}/dispute/${newId()}.${extOf(p.name)}', p.bytes));
                    }
                    await rpc('client_decide_trip', {
                      'p_trip': widget.tripId,
                      'p_accept': false,
                      'p_comment': _comment.text.trim(),
                      'p_photos': paths,
                    });
                  }, success: l.decisionRejected);
                  if (!context.mounted) return;
                  setState(() => _busy = false);
                  if (ok) Navigator.pop(context, true);
                },
          child: Text(l.rejectTrip),
        ),
      ]),
    );
  }
}
