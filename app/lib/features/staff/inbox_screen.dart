import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/gen/app_localizations.dart';

final inboxProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  // A new notification (receipt, refusal, lost GPS...) refreshes the list.
  ref.watch(unreadCountProvider);
  return rows(await rpc('staff_inbox'));
});

/// Review P-1: one list of everything that waits for staff, newest first, each with where to act.
class StaffInboxScreen extends ConsumerWidget {
  const StaffInboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(inboxProvider.future),
      child: AsyncBody(
        value: ref.watch(inboxProvider),
        onRetry: () => ref.invalidate(inboxProvider),
        data: (list) => list.isEmpty
            ? EmptyState(l.inboxEmpty)
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 32),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (c, i) {
                  final it = list[i];
                  final kind = it['kind'] as String;
                  final (icon, color, label) = inboxKind(l, kind);
                  final who = [
                    if (it['order_number'] != null) '№${it['order_number']}',
                    if (it['name'] != null) '${it['name']}',
                    if (it['plate'] != null) '${it['plate']}',
                  ].join(' · ');
                  final detail = kind == 'gps_suspect' ? gpsSuspectText(l, it['detail'] as String?) : it['detail'] as String?;
                  return RowTile(
                    leading: Icon(icon, color: color),
                    title: Text(label),
                    subtitle: Text([
                      if (who.isNotEmpty) who,
                      if (detail != null && detail.isNotEmpty) detail,
                      ago(l, parseTs(it['at'])),
                    ].join(' · ')),
                    trailing: kind == 'gps_suspect'
                        ? TextButton(
                            onPressed: () async {
                              await runAction(context, () async => rpc('staff_clear_gps_suspect', {'p_trip': it['trip_id']}),
                                  success: l.saved);
                              ref.invalidate(inboxProvider);
                            },
                            child: Text(l.gpsChecked),
                          )
                        : null,
                    onTap: () => context.go(inboxTarget(it)),
                  );
                },
              ),
      ),
    );
  }
}

(IconData, Color, String) inboxKind(L l, String kind) => switch (kind) {
      'receipt' => (Icons.receipt_long, Kvin.warning, l.inboxReceipt),
      'driver_docs' => (Icons.badge, Kvin.warning, l.inboxDriverDocs),
      'refused' => (Icons.person_off, Kvin.danger, l.inboxRefused),
      'refund' => (Icons.undo, Kvin.goldLight, l.inboxRefund),
      'dispute' => (Icons.gavel, Kvin.danger, l.inboxDispute),
      'no_gps' => (Icons.gps_off, Kvin.danger, l.inboxNoGps),
      'gps_suspect' => (Icons.location_disabled, Kvin.warning, l.gpsSuspect),
      _ => (Icons.notifications_none, Kvin.textMuted, kind),
    };

/// Where each item is handled: the order for receipts and refusals, the driver for documents,
/// finance for refunds, the trip for disputes and GPS problems.
String inboxTarget(Map it) {
  String? s(String k) => it[k]?.toString();
  return switch (it['kind']) {
    'driver_docs' => '/staff/drivers/${s('driver_id')}',
    'refund' => '/staff/finance',
    'dispute' || 'no_gps' || 'gps_suspect' => '/staff/trips/${s('trip_id')}',
    _ => s('order_id') != null ? '/staff/orders/${s('order_id')}' : '/staff',
  };
}
