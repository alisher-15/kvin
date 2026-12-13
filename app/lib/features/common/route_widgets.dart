import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import 'trip_data.dart';
import 'trip_widgets.dart';

export '../../core/labels.dart' show countryName, countryInto, clientStageLabel, Tone, toneColor, stageTone;

// ============================================================== data

/// `trip_route(p_trip)`: origin, destination, stops[] with state, current, eta, status, client_stage.
final tripRouteProvider = FutureProvider.autoDispose.family<Json?, String>((ref, tripId) async {
  final data = await rpc('trip_route', {'p_trip': tripId});
  return data is Map ? data.cast<String, dynamic>() : null;
});

/// `order_route(p_order)`: origin, destination, stops[] (avg_hours), trucks[] of the convoy.
final orderRouteProvider = FutureProvider.autoDispose.family<Json?, String>((ref, orderId) async {
  final data = await rpc('order_route', {'p_order': orderId});
  return data is Map ? data.cast<String, dynamic>() : null;
});

List<Json> routeStops(Json? route) =>
    [for (final s in (route?['stops'] as List?) ?? const []) if (s is Map) s.cast<String, dynamic>()];

List<Json> routeTrucks(Json? route) =>
    [for (final s in (route?['trucks'] as List?) ?? const []) if (s is Map) s.cast<String, dynamic>()];

Json? _map(dynamic v) => v is Map ? v.cast<String, dynamic>() : null;

/// A track point: `[lat, lon, ...]` or `{lat, lon}`.
LatLng? _pt(dynamic pt) => pt is List && pt.length >= 2
    ? _ll(pt[0], pt[1])
    : pt is Map
        ? _ll(pt['lat'], pt['lon'])
        : null;

LatLng? _ll(dynamic lat, dynamic lon) {
  final a = asNum(lat), b = asNum(lon);
  return a == null || b == null ? null : LatLng(a.toDouble(), b.toDouble());
}

/// Public tracking link of a token (T-6, page `/t/:token`). The web build keeps go_router's default
/// hash URL strategy, so the path goes after `#`.
String trackingUrl(String token) => '${Config.webAppUrl}/#/t/$token';

// ============================================================== text helpers

/// «14:20» today, «12.12 14:20» on another day.
String fmtClock(DateTime d, String lang) {
  final n = DateTime.now();
  final same = d.year == n.year && d.month == n.month && d.day == n.day;
  return DateFormat(same ? 'HH:mm' : 'dd.MM HH:mm', lang).format(d);
}

/// «40 мин», «5 ч», «2,5 ч».
String fmtHours(L l, num? hours, String lang) {
  if (hours == null) return '—';
  if (hours < 1) return l.trkMinShort('${(hours * 60).round()}');
  final v = hours >= 3 ? hours.round() : (hours * 2).round() / 2;
  return l.trkHoursShort(NumberFormat.decimalPattern(lang).format(v));
}

/// «KZ → UZ», kept left-to-right inside Persian text.
String countryDir(String? a, String? b) => '\u2066${a ?? '?'} → ${b ?? '?'}\u2069';

String _sep(String lang) => lang == 'fa' ? '، ' : ', ';

/// T-5: «Прибудет примерно 14–15 декабря», or null when the API gives no ETA.
/// [eta]: `{from, to}` or a single timestamp (the public page gives the latest `to`).
String? etaLine(L l, String lang, dynamic eta) {
  final m = eta is String ? {'from': eta, 'to': eta} : _map(eta);
  final from = parseTs(m?['from']);
  final to = parseTs(m?['to']) ?? from;
  if (from == null || to == null) return null;
  final dm = DateFormat('d MMMM', lang);
  final String dates;
  if (from.year == to.year && from.month == to.month) {
    dates = from.day == to.day ? dm.format(to) : '${DateFormat('d', lang).format(from)}–${dm.format(to)}';
  } else {
    dates = '${dm.format(from)} – ${dm.format(to)}';
  }
  return l.trkEta(dates);
}

/// T-4 / K-5: «Туркменистан, около Мары, 20 мин назад» or «Нет связи с 14:20, последняя точка: Мары».
///
/// Takes a `v_trips` row (near_city, stale, last_point_at, at_checkpoint), an `order_route` truck
/// (city, stale, last_point_at), a `trip_route` result (uses its `current`) or `current` itself.
/// Null when there is no position yet.
String? whereNowLine(L l, String lang, Map<String, dynamic> tripOrTruck) {
  final m = tripOrTruck;
  final cur = _map(m['current']) ?? m;
  final city = _map(cur['city']) ?? _map(cur['near_city']) ?? _map(m['near_city']);
  final at = parseTs(cur['last_point_at'] ?? cur['at'] ?? m['last_point_at']);
  final stale = cur['stale'] == true || m['stale'] == true;
  final cityName = city == null ? null : locName(city['name'], lang);
  if (at == null) return null;
  if (stale) {
    return cityName == null || cityName.isEmpty
        ? l.trkNoSignalSinceShort(fmtClock(at, lang))
        : l.trkNoSignalSince(cityName, fmtClock(at, lang)); // generated args are alphabetical: city, time
  }
  final cp = _map(m['at_checkpoint']);
  if (cp != null && cp['name'] != null) {
    return l.trkAtCheckpointSince(locName(cp['name'], lang), fmtClock(parseTs(cp['arrived_at']) ?? at, lang));
  }
  if (cityName != null && cityName.isNotEmpty) {
    // generated args are alphabetical: ago, city, country
    return l.trkWhereNow(ago(l, at), cityName, countryName(l, city!['country_code'] as String?));
  }
  return l.trkLastPointAgo(ago(l, at));
}

/// K-2: «Въехал в Узбекистан, КПП Жибек Жолы, 14:20, на границе 5 ч».
///
/// [e]: a `trip_events` border row (country_code, at), `last_border` (country, checkpoint_name, at)
/// or a route stop (name, to_country, left_at, hours). [stop]: the route stop of the same checkpoint,
/// for its name and hours when [e] has none. [withTime]: false where the time is shown next to it.
String borderLine(L l, String lang, Map<String, dynamic> e, {Map<String, dynamic>? stop, bool withTime = true}) {
  final country = (e['to_country'] ?? e['country'] ?? e['country_code'] ?? stop?['to_country']) as String?;
  final rawName = e['checkpoint_name'] ?? (e.containsKey('state') ? e['name'] : null) ?? stop?['name'];
  final name = rawName == null ? null : locName(rawName, lang);
  final at = parseTs(e['left_at'] ?? e['at'] ?? stop?['left_at']);
  final hours = asNum(e['hours'] ?? stop?['hours']);
  return [
    l.trkCrossedInto(countryInto(l, country)),
    if (name != null && name.isNotEmpty) l.trkCheckpoint(name),
    if (at != null && withTime) fmtClock(at, lang),
    if (hours != null) l.trkHoursAtBorder(fmtHours(l, hours, lang)),
  ].join(_sep(lang));
}

/// Direction of a stop: the actual crossing when known, else the planned one.
(String?, String?) stopDir(Json s) =>
    ((s['from_country'] ?? s['country_a']) as String?, (s['to_country'] ?? s['country_b']) as String?);

/// V-2: «Дальше: граница UZ → TM, КПП Алат» (or «Дальше: выгрузка, Мешхед»).
String? nextStopLine(L l, String lang, Json? route) {
  if (route == null) return null;
  final next = routeStops(route).where((s) => s['state'] != 'passed').firstOrNull;
  if (next != null) {
    final (a, b) = stopDir(next);
    // generated args are alphabetical: checkpoint, dir
    return l.trkNextBorder(l.trkCheckpoint(locName(next['name'], lang)), countryDir(a, b));
  }
  final dest = _map(route['destination']);
  if (dest == null) return null;
  return l.trkNextUnloading(locName(dest['name'], lang));
}

/// V-1: the checkpoint the truck stands at — the open crossing the server saw, else a checkpoint
/// still ahead within [radiusKm] of a fresh position (auto-detection off or not yet processed).
Json? checkpointHere(Json? route, {Set<String> skip = const {}, double radiusKm = 5}) {
  final stops = routeStops(route).where((s) => !skip.contains(s['checkpoint_id'])).toList();
  final open = stops.where((s) => s['state'] == 'at').firstOrNull;
  if (open != null) return open;
  final cur = _map(route?['current']);
  final here = _ll(cur?['lat'], cur?['lon']);
  if (here == null || cur?['stale'] == true) return null;
  const dist = Distance();
  for (final s in stops) {
    if (s['state'] == 'passed') continue;
    final p = _ll(s['lat'], s['lon']);
    if (p != null && dist.as(LengthUnit.Kilometer, here, p) <= radiusKm) return s;
  }
  return null;
}

// ============================================================== progress model

const _beforeStart = {'searching', 'found', 'to_loading'};
const _finished = {'unloading', 'delivered'};
const _startStatuses = {'formed', 'to_loading', 'at_loading'};
const _endStatuses = {'arrived', 'unloaded', 'disputed', 'closed'};

/// Where one truck is on the line of `n` nodes (0 = loading, n-1 = unloading):
/// at a node (`node`), or on the segment after `segment`.
class _Pos {
  const _Pos.node(this.index) : onNode = true;
  const _Pos.segment(this.index) : onNode = false;
  final int index;
  final bool onNode;
}

_Pos _truckPos(Json t, List<Json> stops) {
  final n = stops.length + 2;
  final stage = t['client_stage'] as String?;
  final status = t['status'] as String?;
  if (_finished.contains(stage) || _endStatuses.contains(status)) return _Pos.node(n - 1);
  if (_beforeStart.contains(stage) || _startStatuses.contains(status) || (stage == null && status == null)) {
    return const _Pos.node(0);
  }
  final at = t['at_checkpoint_id'];
  if (at != null) {
    final i = stops.indexWhere((s) => s['checkpoint_id'] == at);
    if (i >= 0) return _Pos.node(i + 1);
  }
  final passed = (asNum(t['passed']) ?? 0).toInt().clamp(0, stops.length);
  return _Pos.segment(passed);
}

/// Position of the single trip of a `trip_route` result.
_Pos _tripPos(Json route, List<Json> stops) {
  final n = stops.length + 2;
  final stage = route['client_stage'] as String?;
  final status = route['status'] as String?;
  if (_finished.contains(stage) || _endStatuses.contains(status)) return _Pos.node(n - 1);
  if (_beforeStart.contains(stage) || _startStatuses.contains(status)) return const _Pos.node(0);
  final at = stops.indexWhere((s) => s['state'] == 'at');
  if (at >= 0) return _Pos.node(at + 1);
  return _Pos.segment(stops.where((s) => s['state'] == 'passed').length);
}

/// Index of the furthest reached node (0..n-1) or -1 when nothing has started.
int _reached(_Pos p) => p.onNode ? p.index : p.index;

class _Progress {
  _Progress(this.route) {
    stops = routeStops(route);
    trucks = routeTrucks(route);
    isOrder = route.containsKey('trucks');
    if (isOrder) {
      positions = [for (final t in trucks) _truckPos(t, stops)];
    } else {
      positions = [_tripPos(route, stops)];
    }
    final started = !isOrder
        ? !_beforeStart.contains(route['client_stage']) && !_startStatuses.contains(route['status'])
        : positions.any((p) => !(p.onNode && p.index == 0)) ||
            trucks.any((t) => !_beforeStart.contains(t['client_stage']) && !_startStatuses.contains(t['status']));
    lead = !started || positions.isEmpty ? -1 : positions.map(_reached).reduce((a, b) => a > b ? a : b);
  }
  final Json route;
  late final List<Json> stops;
  late final List<Json> trucks;
  late final bool isOrder;
  late final List<_Pos> positions;

  /// Furthest node reached by the trip (or the lead truck of the convoy); -1: not departed.
  late final int lead;

  int get nodeCount => stops.length + 2;

  /// passed | at | next | ahead for a stop (server state when given, derived for the convoy).
  String stopState(int i) {
    final s = stops[i]['state'] as String?;
    if (s != null) return s;
    final node = i + 1;
    if (positions.any((p) => p.onNode && p.index == node) && lead >= 0) return 'at';
    if (node <= lead) return 'passed';
    if (node == lead + 1 && lead >= 0) return 'next';
    return 'ahead';
  }

  bool nodeReached(int node) {
    if (node == 0) return lead >= 0;
    if (node == nodeCount - 1) return lead >= nodeCount - 1;
    final st = stopState(node - 1);
    return st == 'passed' || st == 'at';
  }
}

// ============================================================== RouteScheme

/// Metro-line scheme of a route: loading — checkpoints — unloading. Passed part solid gold,
/// the rest dashed; at each checkpoint the crossing time and hours at the border (K-1, T-1).
/// Works for `trip_route` (state per stop, current position) and `order_route` (trucks as dots).
/// [compact]: one horizontal line for list rows and headers.
class RouteScheme extends StatelessWidget {
  const RouteScheme({super.key, required this.route, this.compact = false});
  final Map<String, dynamic> route;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = _Progress(route);
    return compact ? _CompactScheme(p) : _FullScheme(p);
  }
}

class _CompactScheme extends StatelessWidget {
  const _CompactScheme(this.p);
  final _Progress p;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final t = Theme.of(context).textTheme;
    final origin = locName(_map(p.route['origin'])?['name'], lang);
    final dest = locName(_map(p.route['destination'])?['name'], lang);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final truckColors = p.isOrder
        ? [for (final tr in p.trucks) toneColor(tripTone('client', tr['status'] as String?, stale: tr['stale'] == true))]
        : [toneColor(_currentTone(p.route))];
    return Semantics(
      label: '$origin ${context.arrow} $dest',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 22,
          child: CustomPaint(
            painter: _LinePainter(
              nodes: p.nodeCount,
              reached: [for (var i = 0; i < p.nodeCount; i++) p.nodeReached(i)],
              atNode: [for (var i = 0; i < p.nodeCount; i++) i > 0 && i < p.nodeCount - 1 && p.stopState(i - 1) == 'at'],
              trucks: p.lead < 0 && !p.isOrder ? const [] : p.positions,
              truckColors: truckColors,
              rtl: rtl,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
              child: Text(origin,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: Kvin.textSecondary))),
          if (p.stops.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('${p.stops.where((s) => p.stopState(p.stops.indexOf(s)) == 'passed').length}/${p.stops.length}',
                  style: t.labelSmall?.copyWith(color: Kvin.textMuted, fontFeatures: Kvin.tabular)),
            ),
          Expanded(
              child: Text(dest,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: t.bodySmall?.copyWith(color: Kvin.textSecondary))),
        ]),
      ]),
    );
  }
}

Tone _currentTone(Json route) {
  final cur = _map(route['current']);
  return tripTone('client', route['status'] as String?, stale: cur?['stale'] == true);
}

/// Horizontal line: nodes evenly spaced, solid up to the last reached node, dashed after.
class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.nodes,
    required this.reached,
    required this.atNode,
    required this.trucks,
    required this.truckColors,
    required this.rtl,
  });
  final int nodes;
  final List<bool> reached, atNode;
  final List<_Pos> trucks;
  final List<Color> truckColors;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 5.0;
    final y = size.height / 2;
    final w = size.width - 2 * r - 4;
    double x(double f) => rtl ? size.width - (r + 2 + f * w) : r + 2 + f * w;
    double fNode(int i) => nodes <= 1 ? 0 : i / (nodes - 1);
    final solid = Paint()
      ..color = Kvin.gold
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final dashed = Paint()
      ..color = Kvin.hairlineStrong
      ..strokeWidth = 2;
    for (var i = 0; i < nodes - 1; i++) {
      final a = x(fNode(i)), b = x(fNode(i + 1));
      if (reached[i + 1]) {
        canvas.drawLine(Offset(a, y), Offset(b, y), solid);
      } else {
        // a truck on this segment: solid up to it
        final onSeg = trucks.any((p) => !p.onNode && p.index == i) && reached[i];
        final mid = (a + b) / 2;
        if (onSeg) canvas.drawLine(Offset(a, y), Offset(mid, y), solid);
        _dash(canvas, Offset(onSeg ? mid : a, y), Offset(b, y), dashed);
      }
    }
    for (var i = 0; i < nodes; i++) {
      final c = Offset(x(fNode(i)), y);
      final end = i == 0 || i == nodes - 1;
      final fill = Paint()..color = reached[i] ? Kvin.gold : Kvin.surface;
      final ring = Paint()
        ..color = atNode[i] ? Kvin.goldLight : (reached[i] ? Kvin.gold : Kvin.hairlineStrong)
        ..style = PaintingStyle.stroke
        ..strokeWidth = atNode[i] ? 2.5 : 1.5;
      canvas.drawCircle(c, end ? r : r - 1, fill);
      canvas.drawCircle(c, end ? r : r - 1, ring);
    }
    for (var k = 0; k < trucks.length; k++) {
      final p = trucks[k];
      final f = p.onNode ? fNode(p.index) : (fNode(p.index) + fNode(p.index + 1)) / 2;
      final color = k < truckColors.length ? truckColors[k] : Kvin.info;
      final c = Offset(x(f), y);
      canvas.drawCircle(c, 6, Paint()..color = Kvin.black);
      canvas.drawCircle(c, 4.5, Paint()..color = color);
    }
  }

  void _dash(Canvas canvas, Offset a, Offset b, Paint p) {
    final len = (b - a).distance;
    if (len <= 0) return;
    final dir = (b - a) / len;
    for (var d = 0.0; d < len; d += 7) {
      canvas.drawLine(a + dir * d, a + dir * (d + 3.5 > len ? len : d + 3.5), p);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => true;
}

class _FullScheme extends StatelessWidget {
  const _FullScheme(this.p);
  final _Progress p;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final rows = <Widget>[];
    final n = p.nodeCount;
    for (var i = 0; i < n; i++) {
      final reached = p.nodeReached(i);
      final inSolid = i > 0 && reached;
      final outSolid = i < n - 1 && p.nodeReached(i + 1);
      // trucks of the convoy standing at this node
      final here = [
        for (var k = 0; k < p.positions.length; k++)
          if (p.isOrder && p.positions[k].onNode && p.positions[k].index == i) k
      ];
      if (i == 0 || i == n - 1) {
        final node = _map(p.route[i == 0 ? 'origin' : 'destination']) ?? const {};
        rows.add(_SchemeRow(
          top: i == 0 ? null : (inSolid ? _Rail.solid : _Rail.dashed),
          bottom: i == n - 1 ? null : (outSolid ? _Rail.solid : _Rail.dashed),
          dot: _Dot(kind: i == 0 ? _DotKind.start : _DotKind.finish, reached: reached),
          title: locName(node['name'], lang),
          overline: i == 0 ? l.trkLoadingPoint : l.trkUnloadingPoint,
          country: node['country'] as String? ?? node['country_code'] as String?,
          lines: const [],
          trucks: [for (final k in here) p.trucks[k]],
        ));
      } else {
        final s = p.stops[i - 1];
        final state = p.stopState(i - 1);
        final (a, b) = stopDir(s);
        final arrived = parseTs(s['arrived_at']);
        final left = parseTs(s['left_at']);
        final hours = asNum(s['hours']);
        final avg = asNum(s['avg_hours']);
        final lines = <(String, Color)>[
          if (state == 'passed' && left != null)
            (
              [
                l.trkPassedAt(fmtClock(left, lang)),
                if (hours != null) l.trkHoursAtBorder(fmtHours(l, hours, lang)),
              ].join(_sep(lang)),
              Kvin.textSecondary
            ),
          if (state == 'at')
            (
              [
                if (arrived != null) l.trkWaitingSince(fmtClock(arrived, lang)),
                if (arrived != null) fmtHours(l, DateTime.now().difference(arrived).inMinutes / 60, lang),
                if (avg != null) l.trkUsually(fmtHours(l, avg, lang)),
              ].join(_sep(lang)),
              Kvin.goldLight
            ),
          if ((state == 'next' || state == 'ahead') && avg != null)
            ('${state == 'next' ? '${l.trkNext} · ' : ''}${l.trkUsually(fmtHours(l, avg, lang))}', Kvin.textMuted)
          else if (state == 'next')
            (l.trkNext, Kvin.textMuted),
        ];
        rows.add(_SchemeRow(
          top: inSolid ? _Rail.solid : _Rail.dashed,
          bottom: outSolid ? _Rail.solid : _Rail.dashed,
          dot: _Dot(kind: _DotKind.checkpoint, reached: reached, active: state == 'at'),
          title: l.trkCheckpoint(locName(s['name'], lang)),
          dir: countryDir(a, b),
          dirNames: '${countryName(l, a)} ${context.arrow} ${countryName(l, b)}',
          lines: lines,
          trucks: [for (final k in here) p.trucks[k]],
          emphasis: state == 'at',
        ));
      }
      // a segment row when someone is on the way between this node and the next
      if (i < n - 1) {
        final between = [
          for (var k = 0; k < p.positions.length; k++)
            if (!p.positions[k].onNode && p.positions[k].index == i) k
        ];
        if (between.isNotEmpty && p.lead >= 0) {
          final where = p.isOrder ? null : whereNowLine(l, lang, p.route);
          rows.add(_SchemeRow(
            top: _Rail.solid,
            bottom: _Rail.dashed,
            dot: _Dot(
                kind: _DotKind.truck,
                reached: true,
                color: p.isOrder ? Kvin.info : toneColor(_currentTone(p.route))),
            title: null,
            lines: [if (where != null) (where, Kvin.text)],
            trucks: p.isOrder ? [for (final k in between) p.trucks[k]] : const [],
            slim: true,
          ));
        }
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

enum _Rail { solid, dashed }

enum _DotKind { start, finish, checkpoint, truck }

class _Dot {
  const _Dot({required this.kind, required this.reached, this.active = false, this.color});
  final _DotKind kind;
  final bool reached, active;
  final Color? color;
}

class _SchemeRow extends StatelessWidget {
  const _SchemeRow({
    required this.top,
    required this.bottom,
    required this.dot,
    required this.title,
    required this.lines,
    this.overline,
    this.country,
    this.dir,
    this.dirNames,
    this.trucks = const [],
    this.emphasis = false,
    this.slim = false,
  });
  final _Rail? top, bottom;
  final _Dot dot;
  final String? title, overline, country, dir, dirNames;
  final List<(String, Color)> lines;
  final List<Json> trucks;
  final bool emphasis, slim;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l = context.l;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 28,
          child: CustomPaint(painter: _RailPainter(top: top, bottom: bottom), child: Center(child: _dotWidget())),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: slim ? 6 : 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (overline != null)
                Text(overline!, style: t.labelSmall?.copyWith(color: Kvin.textMuted, letterSpacing: 0.4)),
              if (title != null)
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(title!,
                      style: t.bodyLarge?.copyWith(
                          fontWeight: emphasis || dot.kind != _DotKind.checkpoint ? FontWeight.w700 : FontWeight.w600,
                          color: dot.reached || emphasis ? Kvin.text : Kvin.textSecondary)),
                  if (dir != null)
                    Tooltip(message: dirNames ?? '', child: CodeBadge(dir!)),
                  if (country != null) CodeBadge(country!, tooltip: countryName(l, country)),
                ]),
              for (final (text, color) in lines)
                if (text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(text, style: t.bodySmall?.copyWith(color: color, fontFeatures: Kvin.tabular)),
                  ),
              if (trucks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final tr in trucks)
                      if (tr['plate'] != null) PlateBadge(tr['plate'] as String),
                  ]),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _dotWidget() {
    switch (dot.kind) {
      case _DotKind.truck:
        final c = dot.color ?? Kvin.info;
        return Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: Kvin.black,
            shape: BoxShape.circle,
            border: Border.all(color: c, width: 2),
            boxShadow: [BoxShadow(color: c.withValues(alpha: 0.4), blurRadius: 8)],
          ),
          child: Icon(Icons.local_shipping, size: 12, color: c),
        );
      case _DotKind.checkpoint:
        return Container(
          width: dot.active ? 22 : 18,
          height: dot.active ? 22 : 18,
          decoration: BoxDecoration(
            color: dot.reached ? Kvin.gold.withValues(alpha: 0.16) : Kvin.surface,
            shape: BoxShape.circle,
            border: Border.all(
                color: dot.active ? Kvin.goldLight : (dot.reached ? Kvin.gold : Kvin.hairlineStrong),
                width: dot.active ? 2 : 1.5),
          ),
          child: Icon(Icons.flag, size: dot.active ? 12 : 10, color: dot.reached ? Kvin.goldLight : Kvin.textMuted),
        );
      case _DotKind.start:
      case _DotKind.finish:
        return Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: dot.reached ? Kvin.gold : Kvin.surface,
            shape: dot.kind == _DotKind.start ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: dot.kind == _DotKind.finish ? BorderRadius.circular(3) : null,
            border: Border.all(color: dot.reached ? Kvin.gold : Kvin.hairlineStrong, width: 2),
          ),
        );
    }
  }
}

class _RailPainter extends CustomPainter {
  _RailPainter({this.top, this.bottom});
  final _Rail? top, bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2, mid = size.height / 2;
    void seg(_Rail? r, double y1, double y2) {
      if (r == null) return;
      if (r == _Rail.solid) {
        canvas.drawLine(Offset(x, y1), Offset(x, y2), Paint()
          ..color = Kvin.gold
          ..strokeWidth = 2.5);
      } else {
        final p = Paint()
          ..color = Kvin.hairlineStrong
          ..strokeWidth = 2;
        for (var y = y1; y < y2; y += 7) {
          canvas.drawLine(Offset(x, y), Offset(x, (y + 3.5).clamp(y1, y2)), p);
        }
      }
    }

    seg(top, 0, mid);
    seg(bottom, mid, size.height);
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.top != top || old.bottom != bottom;
}

/// Small monospaced code badge («KZ», «KZ → UZ») — instead of emoji flags (no emoji font on the web).
class CodeBadge extends StatelessWidget {
  const CodeBadge(this.code, {super.key, this.tooltip, this.color = Kvin.silver});
  final String code;
  final String? tooltip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: Kvin.surfaceHighest,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(code,
          textDirection: TextDirection.ltr,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, fontFeatures: Kvin.tabular)),
    );
    return tooltip == null ? badge : Tooltip(message: tooltip!, child: badge);
  }
}

// ============================================================== RouteMap

/// Route on the map (K-3, T-8, G-8): loading and unloading, checkpoint flags, the passed part solid
/// (real GPS track when [trackTripIds] are given or the route carries `track` per truck), the rest
/// dashed, and every truck of the convoy.
class RouteMap extends ConsumerWidget {
  const RouteMap({super.key, required this.route, this.height = 280, this.trackTripIds = const [], this.onTruckTap});
  final Map<String, dynamic> route;
  final double height;

  /// Trips whose GPS track (`trip_track`) is drawn as the passed part. Needs a signed-in user;
  /// the public page passes tracks inside the route JSON instead.
  final List<String> trackTripIds;
  final void Function(String tripId)? onTruckTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    final asyncTracks = [for (final id in trackTripIds) ref.watch(tripTrackProvider(id))];
    // Build the map once tracks are known (re-keying while tiles load aborts them, see TripTrackMap).
    if (asyncTracks.any((a) => !a.hasValue && !a.hasError)) {
      return SizedBox(height: height, child: const Center(child: CircularProgressIndicator()));
    }
    final p = _Progress(route);
    final origin = _map(route['origin']);
    final dest = _map(route['destination']);
    final o = _ll(origin?['lat'], origin?['lon']);
    final d = _ll(dest?['lat'], dest?['lon']);
    final stopPts = [for (final s in p.stops) _ll(s['lat'], s['lon'])];

    // GPS tracks: from trip_track or embedded in the route (public page).
    final tracks = <List<LatLng>>[
      for (final a in asyncTracks) [for (final pt in a.value ?? const <List<dynamic>>[]) ?_pt(pt)],
      for (final t in p.trucks)
        if (t['track'] is List) [for (final pt in t['track'] as List) ?_pt(pt)],
    ].where((t) => t.length > 1).toList();

    // Current positions.
    final cur = _map(route['current']);
    final tripPos = _ll(cur?['lat'], cur?['lon']);
    final truckPts = <(Json, LatLng)>[
      for (final t in p.trucks)
        if (_ll(t['last_lat'], t['last_lon']) case final ll?) (t, ll),
    ];

    // Node chain: origin, stops, destination (with coordinates).
    final nodes = <(int, LatLng)>[
      if (o != null) (0, o),
      for (var i = 0; i < stopPts.length; i++)
        if (stopPts[i] != null) (i + 1, stopPts[i]!),
      if (d != null) (p.nodeCount - 1, d),
    ];
    // Where the solid part ends: the trip's position, or the lead truck.
    LatLng? head = tripPos;
    if (head == null && truckPts.isNotEmpty) {
      var best = -1;
      for (var k = 0; k < p.trucks.length; k++) {
        final ll = _ll(p.trucks[k]['last_lat'], p.trucks[k]['last_lon']);
        if (ll == null) continue;
        final r = _reached(p.positions[k]);
        if (r > best) {
          best = r;
          head = ll;
        }
      }
    }
    final reachedNodes = [for (final n in nodes) if (p.nodeReached(n.$1) && p.lead >= 0) n.$2];
    final aheadNodes = [for (final n in nodes) if (!(p.nodeReached(n.$1) && p.lead >= 0)) n.$2];
    final solidStraight = tracks.isEmpty && p.lead >= 0 ? [...reachedNodes, ?head] : const <LatLng>[];
    final dashed = [
      if (p.lead >= 0) (head ?? (reachedNodes.isNotEmpty ? reachedNodes.last : null)) else null,
      ...aheadNodes,
    ].whereType<LatLng>().toList();

    final all = [...nodes.map((n) => n.$2), ...truckPts.map((t) => t.$2), ?tripPos, for (final t in tracks) ...t];
    if (all.isEmpty) {
      return SizedBox(height: 60, child: Center(child: Text(l.trkRouteNotReady)));
    }
    final bounds = all.length > 1 ? LatLngBounds.fromPoints(all) : null;
    final tone = _currentTone(route);
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Kvin.radius),
        child: FlutterMap(
          key: ValueKey('route-${all.length}-${tracks.length}'),
          options: MapOptions(
            initialCenter: all.first,
            initialZoom: 6,
            initialCameraFit: bounds == null
                ? null
                : CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(44), maxZoom: mapFitMaxZoom),
          ),
          children: [
            tileLayer(),
            PolylineLayer(polylines: [
              if (dashed.length > 1)
                Polyline(
                  points: dashed,
                  strokeWidth: 3,
                  color: Kvin.silver.withValues(alpha: 0.7),
                  pattern: StrokePattern.dashed(segments: const [10, 8]),
                ),
              if (solidStraight.length > 1)
                Polyline(points: solidStraight, strokeWidth: 4, color: Kvin.gold, borderStrokeWidth: 2, borderColor: Kvin.black),
              for (final t in tracks)
                Polyline(points: t, strokeWidth: 4, color: Kvin.gold, borderStrokeWidth: 2, borderColor: Kvin.black),
            ]),
            MarkerLayer(markers: [
              if (o != null) Marker(point: o, width: 22, height: 22, child: _endMarker(start: true)),
              if (d != null) Marker(point: d, width: 26, height: 26, child: _endMarker(start: false)),
              for (var i = 0; i < p.stops.length; i++)
                if (stopPts[i] != null)
                  Marker(
                    point: stopPts[i]!,
                    width: 26,
                    height: 26,
                    child: Tooltip(
                      message: l.trkCheckpoint(locName(p.stops[i]['name'], lang)),
                      child: _flagMarker(p.stopState(i)),
                    ),
                  ),
              if (tripPos != null && !p.isOrder)
                Marker(point: tripPos, width: 40, height: 40, child: truckMarker(toneColor(tone))),
              for (final (t, ll) in truckPts)
                Marker(
                  point: ll,
                  width: 120,
                  height: 58,
                  child: GestureDetector(
                    onTap: onTruckTap == null || t['trip_id'] == null ? null : () => onTruckTap!(t['trip_id'] as String),
                    child: truckMarker(
                        toneColor(tripTone('client', t['status'] as String?, stale: t['stale'] == true)),
                        label: t['plate'] as String?),
                  ),
                ),
            ]),
            const MapAttribution(),
          ],
        ),
      ),
    );
  }

  Widget _endMarker({required bool start}) => Container(
        decoration: BoxDecoration(
          color: Kvin.black,
          shape: start ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: start ? null : BorderRadius.circular(6),
          border: Border.all(color: Kvin.goldLight, width: 2),
        ),
        child: Icon(start ? Icons.circle : Icons.sports_score, size: start ? 8 : 15, color: Kvin.goldLight),
      );

  Widget _flagMarker(String state) {
    final reached = state == 'passed' || state == 'at';
    final c = state == 'at' ? Kvin.goldLight : (reached ? Kvin.gold : Kvin.silver);
    return Container(
      decoration: BoxDecoration(
        color: Kvin.black,
        shape: BoxShape.circle,
        border: Border.all(color: c.withValues(alpha: reached ? 1 : 0.6), width: state == 'at' ? 2.5 : 1.5),
      ),
      child: Icon(Icons.flag, size: 14, color: c),
    );
  }
}
