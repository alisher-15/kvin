import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/notification_text.dart';
import '../../core/router.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/gen/app_localizations.dart';

/// Types that need someone's attention: shown on top while unread (G-5).
const importantNotificationTypes = {
  'border_near', // driver: confirm the crossing (V-1)
  'reserve_offer', // driver: a place is offered for 3 h
  'receipt_review', // staff: a receipt to check
  'trip_unloaded', // client: accept the trip
  'trip_without_cars',
  'doc_expiring',
  'driver_refused',
  'trip_disputed',
  'dispute_opened',
  'booking_cancelled',
  'booking_rejected',
  'no_show',
  'doc_rejected',
  'hold_expired',
  'order_cancelled',
  'payout_deduction',
  'trip_stale',
  'trip_no_data',
};

bool isImportantNotification(String? type) =>
    type != null && (importantNotificationTypes.contains(type) || type.contains('stale') || type.contains('no_data'));

/// G-5: the bell — important unread on top, the rest grouped by trip / order, newest group first.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _expanded = <String>{};

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final role = ref.watch(profileProvider).value?.role ?? 'driver';
    final list = ref.watch(notificationsStreamProvider);
    final unread = ref.watch(unreadCountProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.notifications),
        actions: [
          TextButton(
            onPressed: unread == 0 ? null : () => runAction(context, () async => rpc('mark_notifications_read')),
            child: Text(l.markAllRead),
          ),
        ],
      ),
      body: AsyncBody(
        value: list,
        data: (items) {
          if (items.isEmpty) return EmptyState(l.trkNoNotifications, icon: Icons.notifications_none);
          final important = [
            for (final n in items)
              if (n['read_at'] == null && isImportantNotification(n['type'] as String?)) n
          ];
          final importantIds = {for (final n in important) n['id']};
          // group key: trip, else order, else general; groups keep the order of their newest item
          final groups = <String, List<Json>>{};
          for (final n in items) {
            if (importantIds.contains(n['id'])) continue;
            final p = _params(n);
            final key = p['trip_id'] != null
                ? 't:${p['trip_id']}'
                : p['order_id'] != null
                    ? 'o:${p['order_id']}'
                    : 'g';
            (groups[key] ??= []).add(n);
          }
          return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            if (important.isNotEmpty) ...[
              _GroupHeader(title: l.trkImportant, icon: Icons.priority_high_rounded, color: Kvin.danger),
              for (final n in important) _NotificationRow(n: n, role: role, important: true),
              const SizedBox(height: 8),
            ],
            for (final e in groups.entries) ...[
              _GroupHeader(
                title: _groupTitle(l, e.key, e.value),
                icon: e.key.startsWith('t:')
                    ? Icons.local_shipping_outlined
                    : e.key.startsWith('o:')
                        ? Icons.inventory_2_outlined
                        : Icons.notifications_none,
                onTap: e.key == 'g' ? null : () => _open(context, role, _params(e.value.first)),
              ),
              for (final n in (_expanded.contains(e.key) ? e.value : e.value.take(3)))
                _NotificationRow(n: n, role: role),
              if (e.value.length > 3 && !_expanded.contains(e.key))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 28),
                    child: TextButton(
                      onPressed: () => setState(() => _expanded.add(e.key)),
                      child: Text(l.trkShowMore('${e.value.length - 3}')),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ]);
        },
      ),
    );
  }

  String _groupTitle(L l, String key, List<Json> items) {
    final number = items.map((n) => _params(n)['order_number']).firstWhere((v) => v != null, orElse: () => null);
    if (key == 'g') return l.trkGeneral;
    if (key.startsWith('t:')) return l.tripTitle('${number ?? ''}');
    return l.orderTitle('${number ?? ''}');
  }
}

Map<String, dynamic> _params(Json n) => (n['params'] as Map?)?.cast<String, dynamic>() ?? {};

void _open(BuildContext context, String role, Map<String, dynamic> params) {
  final target = notificationTarget(role, params);
  if (target != null) context.push(target);
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.title, required this.icon, this.color, this.onTap});
  final String title;
  final IconData icon;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = color ?? secondaryText(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 6),
        child: Row(children: [
          Icon(icon, size: 18, color: c),
          const SizedBox(width: 10),
          Expanded(child: Overline(title)),
          if (onTap != null) Icon(Icons.chevron_right, size: 18, color: mutedText(context)),
        ]),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.n, required this.role, this.important = false});
  final Json n;
  final String role;
  final bool important;

  @override
  Widget build(BuildContext context) {
    final params = _params(n);
    final (title, body) = NotificationTexts.render(n['type'] as String, params, context.lang);
    final unread = n['read_at'] == null;
    final dot = important ? Kvin.danger : Kvin.gold;
    return RowTile(
      leading: AnimatedContainer(
        duration: Kvin.fast,
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: unread ? dot : Colors.transparent,
          boxShadow: unread ? [BoxShadow(color: dot.withValues(alpha: 0.5), blurRadius: 8)] : null,
        ),
      ),
      title: Text(title, style: TextStyle(color: unread ? Kvin.text : secondaryText(context))),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (body.isNotEmpty) Text(body),
        const SizedBox(height: 4),
        Text(fmtDateTime(parseTs(n['created_at']), context.lang),
            style: TextStyle(color: mutedText(context), fontSize: 12)),
      ]),
      onTap: () {
        if (unread) {
          rpc('mark_notifications_read', {
            'p_ids': [n['id']]
          });
        }
        _open(context, role, params);
      },
    );
  }
}
