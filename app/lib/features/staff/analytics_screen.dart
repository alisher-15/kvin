import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../common/route_widgets.dart' show CodeBadge, countryDir;
import 'staff_shell.dart';

List<Json> _list(dynamic data) => [
      for (final r in (data is List ? data : (data is Map ? (data['rows'] ?? data['items'] ?? const []) : const [])) as List)
        if (r is Map) r.cast<String, dynamic>(),
    ];

/// T-10: `staff_border_analytics(p_weeks)` — per week and checkpoint: crossings, average and maximum hours.
final borderAnalyticsProvider = FutureProvider.autoDispose.family<List<Json>, int>(
    (ref, weeks) async => _list(await rpc('staff_border_analytics', {'p_weeks': weeks})));

/// T-10: `staff_route_analytics(p_weeks)` — per week and route: trips, average transit and border hours.
final routeAnalyticsProvider = FutureProvider.autoDispose.family<List<Json>, int>(
    (ref, weeks) async => _list(await rpc('staff_route_analytics', {'p_weeks': weeks})));

DateTime? _week(Json r) => parseTs(r['week'] ?? r['week_start']);

/// Rows of the newest week first, then by the given name.
List<Json> _sorted(List<Json> rows, String Function(Json) name) => [...rows]..sort((a, b) {
    final w = (_week(b) ?? DateTime(0)).compareTo(_week(a) ?? DateTime(0));
    return w != 0 ? w : name(a).compareTo(name(b));
  });

/// T-10: weekly tables for the dispatcher — how long each checkpoint takes and how long each route takes.
class StaffAnalyticsScreen extends ConsumerStatefulWidget {
  const StaffAnalyticsScreen({super.key});

  @override
  ConsumerState<StaffAnalyticsScreen> createState() => _StaffAnalyticsScreenState();
}

class _StaffAnalyticsScreenState extends ConsumerState<StaffAnalyticsScreen> {
  int _weeks = 8;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final borders = ref.watch(borderAnalyticsProvider(_weeks));
    final routes = ref.watch(routeAnalyticsProvider(_weeks));
    final nf = NumberFormat('0.#', lang);
    String h(dynamic v) => asNum(v) == null ? '—' : nf.format(asNum(v));
    String week(Json r) {
      final w = _week(r);
      if (w == null) return '${r['week'] ?? '—'}';
      final end = w.add(const Duration(days: 6));
      return '${DateFormat('dd.MM', lang).format(w)}–${DateFormat('dd.MM', lang).format(end)}';
    }

    String cpName(Json r) => locName(r['name'] ?? r['checkpoint_name'], lang);
    String routeName(Json r) {
      final o = r['origin_name'] ?? r['origin'];
      final d = r['destination_name'] ?? r['destination'];
      if (o == null && d == null) return locName(r['route'], lang);
      return '${locName(o is Map && o.containsKey('name') ? o['name'] : o, lang)} ${context.arrow} '
          '${locName(d is Map && d.containsKey('name') ? d['name'] : d, lang)}';
    }

    Widget table(List<String> headers, List<List<Widget>> body) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 24,
            headingTextStyle: Theme.of(context).textTheme.labelMedium?.copyWith(color: Kvin.textMuted),
            columns: [
              for (var i = 0; i < headers.length; i++) DataColumn(label: Text(headers[i]), numeric: i >= 2),
            ],
            rows: [for (final r in body) DataRow(cells: [for (final c in r) DataCell(c)])],
          ),
        );

    Widget weekCell(List<Json> list, int i) {
      final same = i > 0 && week(list[i - 1]) == week(list[i]);
      return Text(same ? '' : week(list[i]), style: const TextStyle(fontFeatures: Kvin.tabular));
    }

    Widget num(String v) => Text(v, style: const TextStyle(fontFeatures: Kvin.tabular, fontWeight: FontWeight.w600));

    return StaffPage(
      child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Wrap(spacing: 8, runSpacing: 6, children: [
            for (final w in const [4, 8, 12, 26])
              ChoiceChip(label: Text(l.weeksN('$w')), selected: _weeks == w, onSelected: (_) => setState(() => _weeks = w)),
          ]),
        ),
        AsyncBody(
          value: borders,
          onRetry: () => ref.invalidate(borderAnalyticsProvider(_weeks)),
          data: (bRows) => AsyncBody(
            value: routes,
            onRetry: () => ref.invalidate(routeAnalyticsProvider(_weeks)),
            data: (rRows) {
              if (bRows.isEmpty && rRows.isEmpty) return EmptyState(l.analyticsEmpty, icon: Icons.query_stats);
              final b = _sorted(bRows, cpName);
              final r = _sorted(rRows, routeName);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SectionCard(
                  title: l.byCheckpoint,
                  child: b.isEmpty
                      ? Text(l.analyticsEmpty, style: const TextStyle(color: Kvin.textSecondary))
                      : table([l.weekCol, l.colCheckpoint, l.crossingsCol, l.avgHoursCol, l.maxHoursCol], [
                          for (var i = 0; i < b.length; i++)
                            [
                              weekCell(b, i),
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(cpName(b[i])),
                                if (b[i]['country_a'] != null) ...[
                                  const SizedBox(width: 8),
                                  CodeBadge(countryDir(b[i]['country_a'] as String?, b[i]['country_b'] as String?)),
                                ],
                              ]),
                              num('${b[i]['crossings'] ?? b[i]['count'] ?? 0}'),
                              num(h(b[i]['avg_hours'])),
                              num(h(b[i]['max_hours'])),
                            ],
                        ]),
                ),
                SectionCard(
                  title: l.analyticsByRoute,
                  child: r.isEmpty
                      ? Text(l.analyticsEmpty, style: const TextStyle(color: Kvin.textSecondary))
                      : table([l.weekCol, l.route, l.tripsCol, l.avgTransitCol, l.avgBorderCol], [
                          for (var i = 0; i < r.length; i++)
                            [
                              weekCell(r, i),
                              Text(routeName(r[i])),
                              num('${r[i]['trips'] ?? r[i]['count'] ?? 0}'),
                              num(h(r[i]['avg_days'] ?? (asNum(r[i]['avg_transit_hours']) == null ? null : asNum(r[i]['avg_transit_hours'])! / 24))),
                              num(h(r[i]['avg_border_hours'])),
                            ],
                        ]),
                ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}
