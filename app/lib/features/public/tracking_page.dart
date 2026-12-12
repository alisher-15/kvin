import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../common/route_widgets.dart';

/// `public_tracking(p_token)` — readable by `anon` (T-6). No money, phones, names or documents.
final publicTrackingProvider = FutureProvider.autoDispose.family<Json?, String>((ref, token) async {
  final data = await rpc('public_tracking', {'p_token': token});
  return data is Map ? data.cast<String, dynamic>() : null;
});

/// T-6: order tracking page opened from a shared link, without signing in (`/#/t/<token>`).
class PublicTrackingScreen extends ConsumerStatefulWidget {
  const PublicTrackingScreen({super.key, required this.token});
  final String token;

  @override
  ConsumerState<PublicTrackingScreen> createState() => _PublicTrackingScreenState();
}

class _PublicTrackingScreenState extends ConsumerState<PublicTrackingScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // GPS arrives in batches every few minutes; a quiet refresh keeps the page current.
    _timer = Timer.periodic(const Duration(minutes: 3), (_) => ref.invalidate(publicTrackingProvider(widget.token)));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final async = ref.watch(publicTrackingProvider(widget.token));
    final data = async.value;
    final number = data?['order_number'] ?? data?['number'] ?? _map(data?['order'])?['number'];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const KvinLogo(size: 30),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                number == null ? 'KVIN' : l.trkPublicTitle('$number'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(publicTrackingProvider(widget.token)),
          ),
          const LanguageButton(),
        ],
      ),
      body: async.hasError && !async.hasValue
          ? _LinkError(error: async.error!, onRetry: () => ref.invalidate(publicTrackingProvider(widget.token)))
          : !async.hasValue
          ? const Center(child: CircularProgressIndicator())
          : data == null
          ? _LinkError(error: 'LINK_INVALID', onRetry: () => ref.invalidate(publicTrackingProvider(widget.token)))
          : _Body(data: data),
    );
  }
}

Json? _map(dynamic v) => v is Map ? v.cast<String, dynamic>() : null;

class _Body extends StatelessWidget {
  const _Body({required this.data});
  final Json data;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final t = Theme.of(context).textTheme;
    // The route may come nested or at the top level of the answer.
    final route = <String, dynamic>{...data, ...?_map(data['route'])};
    if (!route.containsKey('trucks')) route['trucks'] = data['trucks'] ?? const [];
    final trucks = routeTrucks(route);
    final origin = locName(_map(route['origin'])?['name'], lang);
    final dest = locName(_map(route['destination'])?['name'], lang);
    final stage = (data['client_stage'] ?? _map(data['order'])?['client_stage']) as String?;
    final eta = etaLine(l, lang, data['eta'] ?? route['eta']);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final map = RouteMap(route: route, height: wide ? 620 : 300);

    final header = SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stage != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusChip(clientStageLabel(l, stage), toneColor(stageTone(stage))),
            ),
          const SizedBox(height: 10),
          Text(
            '$origin ${context.arrow} $dest',
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.15),
          ),
          if (_map(data['order']) case final o?) ...[
            const SizedBox(height: 4),
            Text(cargoLine(l, o, lang), style: t.bodyMedium?.copyWith(color: Kvin.textSecondary)),
          ],
          if (eta != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.schedule, size: 18, color: Kvin.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(eta, style: t.bodyMedium?.copyWith(color: Kvin.textSecondary)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 4),
          RouteScheme(route: route),
        ],
      ),
    );
    final trucksCard = trucks.isEmpty
        ? SectionCard(
            child: Text(l.trkNoTrucksYet, style: const TextStyle(color: Kvin.textSecondary)),
          )
        : SectionCard(
            title: l.trucks,
            child: Column(
              children: [
                for (var i = 0; i < trucks.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _PublicTruck(truck: trucks[i]),
                ],
              ],
            ),
          );
    final hint = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Text(
        l.trkPublicHint,
        textAlign: TextAlign.center,
        style: t.bodySmall?.copyWith(color: Kvin.textMuted),
      ),
    );
    if (wide) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: ListView(padding: const EdgeInsets.only(top: 6), children: [header, trucksCard, hint]),
              ),
              Expanded(
                flex: 6,
                child: Padding(padding: const EdgeInsetsDirectional.fromSTEB(4, 12, 16, 16), child: map),
              ),
            ],
          ),
        ),
      );
    }
    return MaxWidth(
      child: ListView(
        padding: const EdgeInsets.only(top: 6),
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: map),
          header,
          trucksCard,
          hint,
        ],
      ),
    );
  }
}

class _PublicTruck extends StatelessWidget {
  const _PublicTruck({required this.truck});
  final Json truck;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lang = context.lang;
    final t = Theme.of(context).textTheme;
    final stage = (truck['client_stage'] as String?) ?? tripClientStage(truck);
    final done = stage == 'delivered' || stage == 'cancelled';
    final stale = truck['stale'] == true;
    final where = done ? null : whereNowLine(l, lang, truck);
    final border = _map(truck['last_border']);
    final borders = [
      for (final b in (truck['borders'] as List?) ?? const [])
        if (b is Map && b['left_at'] != null) {...b.cast<String, dynamic>(), 'state': 'passed'},
    ];
    final eta = done ? null : etaLine(l, lang, truck['eta']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (truck['plate'] != null) PlateBadge(truck['plate'] as String),
              StatusChip(clientStageLabel(l, stage), toneColor(stale && !done ? Tone.problem : stageTone(stage))),
            ],
          ),
          if (where != null) ...[
            const SizedBox(height: 6),
            Text(where, style: t.bodyMedium?.copyWith(color: stale ? Kvin.danger : Kvin.text)),
          ],
          // K-2: every border the truck crossed, in words; the last mark when the list is not given
          if (borders.isNotEmpty)
            for (final b in borders)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(borderLine(l, lang, b), style: t.bodySmall?.copyWith(color: Kvin.textSecondary)),
              )
          else if (border != null && border['country'] != null) ...[
            const SizedBox(height: 2),
            Text(borderLine(l, lang, border), style: t.bodySmall?.copyWith(color: Kvin.textSecondary)),
          ],
          if (eta != null) ...[
            const SizedBox(height: 2),
            Text(eta, style: t.bodySmall?.copyWith(color: Kvin.textSecondary)),
          ],
        ],
      ),
    );
  }
}

/// LINK_INVALID / LINK_EXPIRED: say plainly what happened and what to do.
class _LinkError extends StatelessWidget {
  const _LinkError({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final code = error is String ? error as String : businessCode(error);
    final known = code == 'LINK_INVALID' || code == 'LINK_EXPIRED';
    final text = code != null ? codeText(l, code) : errorText(l, error);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmptyState(text, icon: code == 'LINK_EXPIRED' ? Icons.event_busy : Icons.link_off),
            if (!known) OutlinedButton(onPressed: onRetry, child: Text(l.retry)),
          ],
        ),
      ),
    );
  }
}
