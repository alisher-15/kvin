import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../../core/theme.dart';
import '../common/route_widgets.dart' show fmtHours;
import 'monitoring_screen.dart' show borderNowProvider, borderHours, borderTooLong;

final dashboardProvider = FutureProvider.autoDispose<Json>((ref) async {
  // Refresh whenever a new notification arrives (receipts, disputes...).
  ref.watch(unreadCountProvider);
  return (await rpc('staff_dashboard') as Map).cast<String, dynamic>();
});

/// A-1: what needs the dispatcher's attention.
class StaffDashboardScreen extends ConsumerWidget {
  const StaffDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    // Urgency, not tile type, picks the colour: 0 = act now, 1 = check, 2 = routine.
    final tiles = <(String, String, IconData, String, int)>[
      ('disputes', l.dashDisputes, Icons.gavel, '/staff/disputes', 0),
      ('stale_trips', l.dashStale, Icons.gps_off, '/staff/monitoring', 0),
      ('empty_trips', l.dashEmptyTrips, Icons.remove_shopping_cart_outlined, '/staff/orders', 0),
      ('receipts_pending', l.dashReceipts, Icons.receipt_long, '/staff/orders', 1),
      ('drivers_pending', l.dashDriversPending, Icons.badge, '/staff/drivers', 1),
      ('awaiting_acceptance', l.dashAwaiting, Icons.fact_check_outlined, '/staff/disputes', 1),
      ('deposits_to_refund', l.dashRefunds, Icons.undo, '/staff/finance', 2),
      ('payouts_to_pay', l.dashPayouts, Icons.payments, '/staff/finance', 2),
      ('active_trips', l.dashActiveTrips, Icons.local_shipping, '/staff/monitoring', 2),
      ('open_orders', l.dashOpenOrders, Icons.inventory_2, '/staff/orders', 2),
    ];
    const tone = [Kvin.danger, Kvin.warning, Kvin.goldLight];
    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(borderNowProvider);
        return ref.refresh(dashboardProvider.future);
      },
      child: AsyncBody(
        value: ref.watch(dashboardProvider),
        onRetry: () => ref.invalidate(dashboardProvider),
        data: (d) {
          int n(String k) => (d[k] as num?)?.toInt() ?? 0;
          final hot = tiles.where((t) => n(t.$1) > 0).toList()..sort((a, b) => a.$5.compareTo(b.$5));
          final calm = tiles.where((t) => n(t.$1) == 0).toList();
          Widget grid(List<(String, String, IconData, String, int)> list, {required bool active}) => GridView.extent(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                maxCrossAxisExtent: active ? 300 : 240,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: active ? 1.7 : 2.6,
                children: [
                  for (final (key, label, icon, path, level) in list)
                    _Tile(
                      count: n(key),
                      label: label,
                      icon: icon,
                      color: active ? tone[level] : Kvin.textMuted,
                      urgent: active && level == 0,
                      compact: !active,
                      onTap: () => context.go(path),
                    ),
                ],
              );
          final borders = ref.watch(borderNowProvider).value ?? const <Json>[];
          return ListView(padding: const EdgeInsets.fromLTRB(24, 24, 24, 32), children: [
            if (borders.isNotEmpty) ...[
              _BorderTile(rows: borders, onTap: () => context.go('/staff/monitoring?view=borders')),
              const SizedBox(height: 24),
            ],
            if (hot.isNotEmpty) ...[
              Overline(l.dashAttention),
              const SizedBox(height: 12),
              grid(hot, active: true),
              const SizedBox(height: 32),
            ],
            if (calm.isNotEmpty) ...[
              Overline(l.dashNothingPending),
              const SizedBox(height: 12),
              grid(calm, active: false),
            ],
          ]);
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.count,
    required this.label,
    required this.icon,
    required this.color,
    required this.urgent,
    required this.compact,
    required this.onTap,
  });
  final int count;
  final String label;
  final IconData icon;
  final Color color;
  final bool urgent;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final number = Text('$count',
        style: (compact ? t.titleLarge : t.displaySmall)?.copyWith(
          color: compact ? Kvin.textMuted : Kvin.text,
          fontFeatures: Kvin.tabular,
        ));
    return Pressable(
      onTap: onTap,
      child: Material(
        color: Kvin.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Kvin.radiusL),
          side: BorderSide(color: urgent ? color.withValues(alpha: 0.5) : Kvin.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(compact ? 14 : 18),
            child: compact
                ? Row(children: [
                    Icon(icon, size: 20, color: color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyMedium?.copyWith(color: Kvin.textSecondary)),
                    ),
                    const SizedBox(width: 8),
                    number,
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, size: 20, color: color),
                      ),
                      const Spacer(),
                      Icon(Icons.arrow_outward, size: 18, color: Kvin.textMuted),
                    ]),
                    const Spacer(),
                    number,
                    const SizedBox(height: 2),
                    Text(label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: Kvin.textSecondary)),
                  ]),
          ),
        ),
      ),
    );
  }
}

/// A-5: «На границе сейчас: 4 машины, дольше всех 14 ч на Сарахсе» → monitoring «По КПП».
class _BorderTile extends StatelessWidget {
  const _BorderTile({required this.rows, required this.onTap});
  final List<Json> rows;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final t = Theme.of(context).textTheme;
    final longest = rows.reduce((a, b) => (borderHours(a) ?? 0) >= (borderHours(b) ?? 0) ? a : b);
    final late = borderTooLong(longest);
    final color = late ? Kvin.danger : Kvin.info;
    return Pressable(
      onTap: onTap,
      child: Material(
        color: Kvin.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Kvin.radiusL),
          side: BorderSide(color: late ? color.withValues(alpha: 0.5) : Kvin.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.flag_outlined, color: color),
              ),
              const SizedBox(width: 16),
              Text('${rows.length}', style: t.displaySmall?.copyWith(color: Kvin.text, fontFeatures: Kvin.tabular)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.dashAtBorder, style: t.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    l.dashAtBorderLongest(fmtHours(l, borderHours(longest), lang),
                        locName(longest['checkpoint_name'] ?? longest['name'], lang)),
                    style: t.bodyMedium?.copyWith(color: late ? Kvin.danger : Kvin.textSecondary),
                  ),
                ]),
              ),
              const Icon(Icons.arrow_outward, size: 18, color: Kvin.textMuted),
            ]),
          ),
        ),
      ),
    );
  }
}
