import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import 'driver_account.dart';
import 'drivers_screen.dart';
import 'staff_shell.dart';

final staffDriverProvider = FutureProvider.autoDispose.family<Json, String>((ref, id) async {
  final res = await Future.wait([
    sb.from('v_drivers').select().eq('id', id).single(),
    sb.from('document_types').select().eq('active', true).order('sort', ascending: true),
    sb.from('driver_documents').select().eq('driver_id', id),
    sb.from('v_queue').select().eq('driver_id', id).order('created_at', ascending: false).limit(50),
  ]);
  return {'driver': res[0], 'types': rows(res[1]), 'docs': rows(res[2]), 'bookings': rows(res[3])};
});

/// A-2: driver card — documents review (BR-3), block (BR-5), history.
class StaffDriverScreen extends ConsumerWidget {
  const StaffDriverScreen({super.key, required this.driverId});
  final String driverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    void refresh() {
      ref.invalidate(staffDriverProvider(driverId));
      ref.invalidate(staffDriversProvider);
    }

    return AsyncBody(
      value: ref.watch(staffDriverProvider(driverId)),
      onRetry: refresh,
      data: (data) {
        final d = data['driver'] as Json;
        final types = data['types'] as List<Json>;
        final docs = data['docs'] as List<Json>;
        final bookings = data['bookings'] as List<Json>;
        final blocked = d['status'] == 'blocked';
        return StaffPage(
          child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            SectionCard(
              title: d['full_name'] as String? ?? fmtPhone(d['phone'] as String?),
              actions: [
                StatusChip(verificationLabel(l, d['verification_status'] as String?),
                    statusColor(d['verification_status'] as String?)),
              ],
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                InfoRow(l.phone, fmtPhone(d['phone'] as String?),
                    trailing: IconButton(icon: const Icon(Icons.call), onPressed: () => callPhone(d['phone'] as String))),
                InfoRow(l.citizenship, d['citizenship'] as String? ?? '—'),
                InfoRow(l.extraContact, d['extra_contact'] as String? ?? '—'),
                InfoRow(l.tractorPlate, d['tractor_plate'] as String? ?? '—'),
                InfoRow(l.trailerPlate, d['trailer_plate'] as String? ?? '—'),
                InfoRow(l.truckModel, d['truck_model'] as String? ?? '—'),
                InfoRow(l.bodyType, d['body_name'] == null ? '—' : locName(d['body_name'], context.lang)),
                InfoRow(l.capacityGeneric, truckCapacityLine(l, d, context.lang)),
                if (d['has_adr'] == true) InfoRow(l.dangerous, 'ADR ✓'),
                if (blocked) InfoRow(l.blocked, d['blocked_reason'] as String? ?? ''),
                if (d['must_change_password'] == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: StatusChip(l.tempPasswordNotChanged, statusColor('pending')),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.password),
                    label: Text(l.resetPassword),
                    onPressed: () async {
                      if (await resetDriverPassword(context, driverId)) refresh();
                    },
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: blocked ? null : Theme.of(context).colorScheme.error),
                    icon: Icon(blocked ? Icons.lock_open : Icons.block),
                    label: Text(blocked ? l.unblock : l.block),
                    onPressed: () async {
                      String? reason;
                      if (!blocked) {
                        reason = await promptText(context, l.block, hint: l.enterReason);
                        if (reason == null) return;
                      }
                      if (!context.mounted) return;
                      await runAction(context, () async => rpc('staff_set_user_block',
                          {'p_user': driverId, 'p_blocked': !blocked, 'p_reason': reason}));
                      refresh();
                    },
                  ),
                ]),
              ]),
            ),
            SectionCard(
              title: l.driverDocs,
              child: Column(children: [
                // only the documents of the driver's body type (+ uploaded ones)
                for (final t in types.where((t) => docAppliesTo(t, d['body_type_id'] as String?) ||
                    docs.any((x) => x['type_id'] == t['id'])))
                  _DocReview(type: t, doc: docs.where((x) => x['type_id'] == t['id']).firstOrNull, onChanged: refresh),
              ]),
            ),
            SectionCard(
              title: l.history,
              child: bookings.isEmpty
                  ? Text(l.noData)
                  : Column(children: [
                      for (final b in bookings)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.orderTitle('${b['order_number'] ?? ''}')),
                          subtitle: Text(fmtDateTime(parseTs(b['created_at']), lang)),
                          trailing: Wrap(spacing: 6, children: [
                            StatusChip(bookingStatusLabel(l, b['status'] as String?, staff: true), statusColor(b['status'] as String?)),
                            if (b['deposit_status'] != null)
                              StatusChip(depositStatusLabel(l, b['deposit_status'] as String?),
                                  statusColor(b['deposit_status'] as String?)),
                          ]),
                          onTap: () => context.go('/staff/orders/${b['order_id']}'),
                        ),
                    ]),
            ),
          ]),
        );
      },
    );
  }
}

class _DocReview extends StatelessWidget {
  const _DocReview({required this.type, required this.doc, required this.onChanged});
  final Json type;
  final Json? doc;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final status = doc?['status'] as String?;
    final files = ((doc?['files'] as List?) ?? const []).cast<String>();
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(locName(type['name'], context.lang), style: Theme.of(context).textTheme.titleSmall),
            ),
            StatusChip(docStatusLabel(l, status), statusColor(status ?? 'missing')),
          ]),
          if (doc?['expires_at'] != null) Text('${l.expiresAt}: ${fmtDate(parseTs(doc!['expires_at']), context.lang)}'),
          if (doc?['reject_reason'] != null) Text(l.rejectReasonText(doc!['reject_reason'] as String)),
          if (files.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final f in files) StorageThumb('driver-docs', f, size: 120)]),
          ],
          if (doc != null && status == 'pending')
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton.icon(
                icon: const Icon(Icons.close),
                label: Text(l.reject),
                onPressed: () async {
                  final reason = await promptText(context, l.reject, hint: l.enterReason);
                  if (reason == null || !context.mounted) return;
                  await runAction(context, () async => rpc('staff_review_document',
                      {'p_doc': doc!['id'], 'p_approve': false, 'p_reason': reason}));
                  onChanged();
                },
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                icon: const Icon(Icons.check),
                label: Text(l.approve),
                onPressed: () async {
                  await runAction(context, () async => rpc('staff_review_document', {'p_doc': doc!['id'], 'p_approve': true}));
                  onChanged();
                },
              ),
            ]),
        ]),
      ),
    );
  }
}
