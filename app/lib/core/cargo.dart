import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import 'format.dart';
import 'session.dart';
import 'supa.dart';
import 'theme.dart';

/// Any cargo (docs/MULTICARGO_DESIGN.md): units, body types, the "amounts in the system" switch.

const cargoUnits = ['t', 'm3', 'pallet', 'truck'];

/// Short unit label: "т", "м³", "палл.", "маш.", "авто".
String unitLabel(L l, String? unit) => switch (unit) {
      't' => l.unitT,
      'm3' => l.unitM3,
      'pallet' => l.unitPallet,
      'truck' => l.unitTruck,
      _ => l.unitCar,
    };

String unitLongLabel(L l, String unit) => switch (unit) {
      't' => l.unitTLong,
      'm3' => l.unitM3Long,
      'pallet' => l.unitPalletLong,
      'truck' => l.unitTruckLong,
      _ => l.cargoKindCars,
    };

/// 22, 21.5 (no trailing zeros), localized separators.
String fmtNum(num? v, String locale) {
  if (v == null) return '—';
  return NumberFormat('#,##0.##', locale).format(v);
}

/// "22 т", "8 авто".
String fmtQty(L l, num? v, String? unit, String locale) => '${fmtNum(v, locale)} ${unitLabel(l, unit)}';

bool isGeneral(Map? o) => o?['cargo_kind'] == 'general';

/// Total of an order in its unit: VIN count for cars, quantity for general cargo.
num orderQuantity(Map o) => isGeneral(o) ? (asNum(o['quantity']) ?? 0) : (asNum(o['cars_count']) ?? 0);

/// One line describing the cargo: "Цемент М500 · 100 т" or "Авто: 10".
String cargoLine(L l, Map o, String locale) {
  if (!isGeneral(o)) return l.carsCount(fmtNum(asNum(o['cars_count']) ?? 0, locale));
  return '${o['cargo_name'] ?? ''} · ${fmtQty(l, asNum(o['quantity']), o['unit'] as String?, locale)}';
}

/// What one trip carries: cars count, or fact / plan in the order unit.
String tripLoadLine(L l, Map t, String locale) {
  if (!isGeneral(t)) return l.carsCount('${t['cars_count'] ?? 0}');
  final fact = asNum(t['loaded_qty']);
  final plan = asNum(t['planned_qty']);
  final unit = t['unit'] as String?;
  if (fact != null) return '${l.fact}: ${fmtQty(l, fact, unit, locale)} · ${l.plan}: ${fmtNum(plan, locale)}';
  return '${l.plan}: ${fmtQty(l, plan, unit, locale)}';
}

String? tempLine(L l, Map o) {
  final a = asNum(o['temp_min']);
  final b = asNum(o['temp_max']);
  if (a == null && b == null) return null;
  return l.tempRange(a == null ? '' : fmtNum(a, 'en'), b == null ? '' : fmtNum(b, 'en'));
}

/// settings.prices_enabled (default true = rates and payouts as before).
final pricesEnabledProvider = Provider<bool>((ref) {
  final s = ref.watch(settingsProvider).value ?? const {};
  return s['prices_enabled'] != false;
});

final bodyTypesProvider = FutureProvider<List<Json>>((ref) async {
  ref.watch(sessionProvider);
  if (sb.auth.currentSession == null) return const [];
  return rows(await sb.from('body_types').select().order('sort', ascending: true));
});

String bodyName(List<Json> types, String? id, String lang) {
  final t = types.where((b) => b['id'] == id).firstOrNull;
  return t == null ? '—' : locName(t['name'], lang);
}

String bodyNames(List<Json> types, List? ids, String lang, L l) {
  if (ids == null || ids.isEmpty) return l.anyBody;
  return [for (final id in ids) bodyName(types, id as String, lang)].join(', ');
}

/// A document type applies to a truck body (empty list = every body).
bool docAppliesTo(Map type, String? bodyId) {
  final ids = (type['body_type_ids'] as List?) ?? const [];
  return ids.isEmpty || ids.contains(bodyId);
}

/// Truck capacities as text: "22 т · 82 м³ · 33 палл." or "8 авто".
String truckCapacityLine(L l, Map t, String locale) {
  final parts = <String>[
    if (t['capacity_cars'] != null) fmtQty(l, asNum(t['capacity_cars']), 'car', locale),
    if (t['payload_t'] != null) fmtQty(l, asNum(t['payload_t']), 't', locale),
    if (t['volume_m3'] != null) fmtQty(l, asNum(t['volume_m3']), 'm3', locale),
    if (t['pallets'] != null) fmtQty(l, asNum(t['pallets']), 'pallet', locale),
    if (t['container_ft'] != null) "${t['container_ft']}'",
  ];
  return parts.isEmpty ? '—' : parts.join(' · ');
}

/// Small badges: dangerous goods, temperature range.
class CargoBadges extends StatelessWidget {
  const CargoBadges(this.o, {super.key});
  final Map o;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final temp = tempLine(l, o);
    if (o['dangerous'] != true && temp == null) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 4, children: [
      if (o['dangerous'] == true)
        Chip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(Icons.warning_amber_rounded, size: 18, color: Kvin.danger),
          label: Text(l.dangerous),
        ),
      if (temp != null)
        Chip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(Icons.ac_unit, size: 18, color: Kvin.info),
          label: Directionality(textDirection: TextDirection.ltr, child: Text(temp)),
        ),
    ]);
  }
}
