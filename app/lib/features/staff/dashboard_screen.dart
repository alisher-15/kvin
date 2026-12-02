import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';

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
    final tiles = <(String, String, IconData, String, Color)>[
      ('receipts_pending', l.dashReceipts, Icons.receipt_long, '/staff/orders', const Color(0xFFEF6C00)),
      ('drivers_pending', l.dashDriversPending, Icons.badge, '/staff/drivers', const Color(0xFFEF6C00)),
      ('disputes', l.dashDisputes, Icons.gavel, '/staff/disputes', const Color(0xFFC62828)),
      ('awaiting_acceptance', l.dashAwaiting, Icons.fact_check_outlined, '/staff/disputes', const Color(0xFF6A1B9A)),
      ('deposits_to_refund', l.dashRefunds, Icons.undo, '/staff/finance', const Color(0xFF00838F)),
      ('payouts_to_pay', l.dashPayouts, Icons.payments, '/staff/finance', const Color(0xFF2E7D32)),
      ('active_trips', l.dashActiveTrips, Icons.local_shipping, '/staff/monitoring', const Color(0xFF1565C0)),
      ('stale_trips', l.dashStale, Icons.gps_off, '/staff/monitoring', const Color(0xFFC62828)),
      ('empty_trips', l.dashEmptyTrips, Icons.remove_shopping_cart_outlined, '/staff/orders', const Color(0xFFC62828)),
      ('open_orders', l.dashOpenOrders, Icons.inventory_2, '/staff/orders', const Color(0xFF455A64)),
    ];
    return RefreshIndicator(
      onRefresh: () => ref.refresh(dashboardProvider.future),
      child: AsyncBody(
        value: ref.watch(dashboardProvider),
        onRetry: () => ref.invalidate(dashboardProvider),
        data: (d) => GridView.extent(
          padding: const EdgeInsets.all(16),
          maxCrossAxisExtent: 260,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            for (final (key, label, icon, path, color) in tiles)
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => context.go(path),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(icon, color: color),
                        const Spacer(),
                        Text('${d[key] ?? 0}',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: (d[key] ?? 0) == 0 ? null : color, fontWeight: FontWeight.bold)),
                      ]),
                      const Spacer(),
                      Text(label, style: Theme.of(context).textTheme.titleSmall),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
