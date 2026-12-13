import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/labels.dart';
import '../../core/session.dart';
import '../common/trip_data.dart';
import 'driver_screen.dart' show staffDriverProvider;
import 'order_screen.dart' show staffOrderProvider;
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../core/theme.dart';

class _Dest {
  const _Dest(this.path, this.icon, this.label);
  final String path;
  final IconData icon;
  final String Function(L) label;
}

final _destinations = <_Dest>[
  _Dest('/staff', Icons.dashboard_outlined, (l) => l.dashboard),
  _Dest('/staff/inbox', Icons.inbox_outlined, (l) => l.inbox),
  _Dest('/staff/orders', Icons.inventory_2_outlined, (l) => l.orders),
  _Dest('/staff/drivers', Icons.badge_outlined, (l) => l.drivers),
  _Dest('/staff/clients', Icons.business_outlined, (l) => l.clients),
  _Dest('/staff/monitoring', Icons.map_outlined, (l) => l.monitoring),
  _Dest('/staff/analytics', Icons.query_stats, (l) => l.analytics),
  _Dest('/staff/disputes', Icons.gavel_outlined, (l) => l.disputes),
  _Dest('/staff/finance', Icons.payments_outlined, (l) => l.finance),
  _Dest('/staff/audit', Icons.history, (l) => l.audit),
  _Dest('/staff/deletions', Icons.person_remove_outlined, (l) => l.deletionRequests),
  _Dest('/staff/admin', Icons.admin_panel_settings_outlined, (l) => l.admin),
];

/// Dispatcher workspace: navigation rail on desktop/tablet, drawer on phones (TZ 6.3: web + mobile).
class StaffShell extends ConsumerWidget {
  const StaffShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final profile = ref.watch(profileProvider).value;
    final dests = _destinations.where((d) => d.path != '/staff/admin' || (profile?.isAdmin ?? false)).toList();
    // A trip card belongs to its order: highlight "Orders" there.
    final loc = location.startsWith('/staff/trips') ? '/staff/orders' : location;
    var selected = 0;
    for (var i = 0; i < dests.length; i++) {
      if (dests[i].path == '/staff' ? loc == '/staff' : loc.startsWith(dests[i].path)) selected = i;
    }
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final crumbs = _crumbs(context, ref, location, dests[selected].label(l), dests[selected].path);
    final parent = crumbs.length > 1 ? crumbs[crumbs.length - 2].path : null;
    final appBar = AppBar(
      // G-3: on nested screens the leading button goes one level up (go_router `go`, no stack on the web).
      leading: parent == null
          ? null
          : IconButton(
              tooltip: l.navBack,
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.go(parent),
            ),
      automaticallyImplyLeading: parent == null,
      titleSpacing: parent == null ? null : 4,
      title: _Breadcrumbs(crumbs: crumbs, full: wide),
      actions: [
        ...commonActions(),
        PopupMenuButton<String>(
          icon: const Icon(Icons.account_circle_outlined),
          itemBuilder: (_) => [
            PopupMenuItem(enabled: false, child: Text('${profile?.fullName ?? ''}\n${roleLabel(l, profile?.role)}')),
            PopupMenuItem(value: 'logout', child: Text(l.logout)),
          ],
          onSelected: (v) {
            if (v == 'logout') sb.auth.signOut();
          },
        ),
      ],
    );
    if (wide) {
      return Scaffold(
        appBar: appBar,
        body: Row(children: [
          NavigationRail(
            extended: MediaQuery.sizeOf(context).width >= 1300,
            minExtendedWidth: 232,
            leading: Padding(
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 20),
              child: MediaQuery.sizeOf(context).width >= 1300
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      const KvinLogo(size: 40),
                      const SizedBox(width: 12),
                      Text(l.appTitle,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: Kvin.goldLight, letterSpacing: 4)),
                      const SizedBox(width: 72),
                    ])
                  : const KvinLogo(size: 40),
            ),
            selectedIndex: selected,
            labelType: MediaQuery.sizeOf(context).width >= 1300 ? null : NavigationRailLabelType.all,
            onDestinationSelected: (i) => context.go(dests[i].path),
            destinations: [
              for (final d in dests) NavigationRailDestination(icon: Icon(d.icon), label: Text(d.label(l))),
            ],
          ),
          const VerticalDivider(width: 1, color: Kvin.hairline),
          Expanded(child: child),
        ]),
      );
    }
    return Scaffold(
      appBar: appBar,
      drawer: NavigationDrawer(
        selectedIndex: selected,
        onDestinationSelected: (i) {
          Navigator.pop(context);
          context.go(dests[i].path);
        },
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
            child: Row(children: [
              const KvinLogo(size: 40),
              const SizedBox(width: 12),
              Text(l.appTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Kvin.goldLight, letterSpacing: 4)),
            ]),
          ),
          for (final d in dests) NavigationDrawerDestination(icon: Icon(d.icon), label: Text(d.label(l))),
        ],
      ),
      body: child,
    );
  }
}

class _Crumb {
  const _Crumb(this.label, this.path);
  final String label;
  final String? path;
}

/// G-3: where the dispatcher is — «Заказы › №1001 › Рейс 777AAA02». Labels of nested
/// screens come from the same providers the screens use (shared cache, no extra query).
List<_Crumb> _crumbs(BuildContext context, WidgetRef ref, String location, String section, String sectionPath) {
  final l = context.l;
  final seg = Uri.parse(location).pathSegments; // [staff, orders, <id>, edit]
  final root = _Crumb(section, sectionPath);
  if (seg.length < 3) return [root];
  String orderLabel(String id) {
    final n = ref.watch(staffOrderProvider(id)).value?['number'];
    return n == null ? '…' : '№$n';
  }

  switch (seg[1]) {
    case 'orders':
      if (seg[2] == 'new') return [root, _Crumb(l.newOrder, null)];
      final id = seg[2];
      return [
        root,
        _Crumb(orderLabel(id), seg.length > 3 ? '/staff/orders/$id' : null),
        if (seg.length > 3 && seg[3] == 'edit') _Crumb(l.edit, null),
      ];
    case 'trips':
      final t = ref.watch(tripProvider(seg[2])).value;
      final orderId = t?['order_id'] as String?;
      return [
        _Crumb(l.orders, '/staff/orders'),
        if (orderId != null) _Crumb('№${t!['order_number']}', '/staff/orders/$orderId'),
        _Crumb(l.tripCrumb('${t?['tractor_plate'] ?? '…'}'), null),
      ];
    case 'drivers':
      final name = (ref.watch(staffDriverProvider(seg[2])).value?['driver'] as Map?)?['full_name'];
      return [root, _Crumb('${name ?? '…'}', null)];
    case 'admin':
      if (seg[2] == 'checkpoints') return [root, _Crumb(l.checkpointsDirectory, null)];
  }
  return [root];
}

class _Breadcrumbs extends StatelessWidget {
  const _Breadcrumbs({required this.crumbs, required this.full});
  final List<_Crumb> crumbs;

  /// Wide screens show the whole path; phones only the current screen (the back button covers the rest).
  final bool full;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (!full || crumbs.length == 1) {
      return Text(crumbs.last.label, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    return Row(children: [
      for (var i = 0; i < crumbs.length; i++) ...[
        if (i > 0) const Icon(Icons.chevron_right, size: 18, color: Kvin.textMuted),
        if (i == crumbs.length - 1)
          Flexible(child: Text(crumbs[i].label, maxLines: 1, overflow: TextOverflow.ellipsis))
        else
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Kvin.textSecondary,
              textStyle: t.titleMedium,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 36),
            ),
            onPressed: crumbs[i].path == null ? null : () => context.go(crumbs[i].path!),
            child: Text(crumbs[i].label),
          ),
      ],
    ]);
  }
}

/// Max-width wrapper so tables don't stretch on huge screens.
class StaffPage extends StatelessWidget {
  const StaffPage({super.key, required this.child, this.maxWidth = 1200});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}
