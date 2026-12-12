import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/config.dart';
import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../l10n/gen/app_localizations.dart';

/// TZ 6.5: PDF reports (trip / order). Fonts are bundled, so the report renders
/// Cyrillic, Kazakh and Persian without internet access to Google Fonts.
abstract final class Reports {
  static pw.ThemeData? _theme;

  static Future<pw.ThemeData> _fonts() async {
    if (_theme != null) return _theme!;
    Future<pw.Font> f(String p) async => pw.Font.ttf(await rootBundle.load(p));
    final regular = await f('assets/fonts/NotoSans-Regular.ttf');
    final bold = await f('assets/fonts/NotoSans-Bold.ttf');
    final fa = await f('assets/fonts/Vazirmatn-Regular.ttf');
    final faBold = await f('assets/fonts/Vazirmatn-Bold.ttf');
    return _theme = pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: [fa, faBold]);
  }

  static pw.Widget _kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 150, child: pw.Text(k, style: const pw.TextStyle(color: PdfColors.grey700))),
          pw.Expanded(child: pw.Text(v)),
        ]),
      );

  static pw.Widget _h(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
        child: pw.Text(t, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
      );

  /// Simple vector sketch of the GPS track (no tile server needed).
  static pw.Widget _trackSketch(List<dynamic> track) {
    if (track.length < 2) return pw.SizedBox();
    final pts = [for (final p in track) ((p[1] as num).toDouble(), (p[0] as num).toDouble())]; // (lon, lat)
    final minX = pts.map((p) => p.$1).reduce(math.min), maxX = pts.map((p) => p.$1).reduce(math.max);
    final minY = pts.map((p) => p.$2).reduce(math.min), maxY = pts.map((p) => p.$2).reduce(math.max);
    final spanX = math.max(maxX - minX, 1e-6), spanY = math.max(maxY - minY, 1e-6);
    return pw.Container(
      height: 180,
      decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400)),
      child: pw.CustomPaint(
        size: const PdfPoint(500, 180),
        painter: (canvas, size) {
          final scale = math.min((size.x - 20) / spanX, (size.y - 20) / spanY);
          PdfPoint map((double, double) p) => PdfPoint(10 + (p.$1 - minX) * scale, 10 + (p.$2 - minY) * scale);
          canvas
            ..setStrokeColor(PdfColors.blue800)
            ..setLineWidth(1.5);
          final first = map(pts.first);
          canvas.moveTo(first.x, first.y);
          for (final p in pts.skip(1)) {
            final q = map(p);
            canvas.lineTo(q.x, q.y);
          }
          canvas.strokePath();
          final last = map(pts.last);
          canvas
            ..setFillColor(PdfColors.green700)
            ..drawEllipse(first.x, first.y, 4, 4)
            ..fillPath()
            ..setFillColor(PdfColors.red700)
            ..drawEllipse(last.x, last.y, 4, 4)
            ..fillPath();
        },
      ),
    );
  }

  /// T-9: actual crossings of a `trip_route` result (stops with an arrival), in route order.
  static List<Json> crossings(Json? route) => [
        for (final s in (route?['stops'] as List?) ?? const [])
          if (s is Map && (s['arrived_at'] != null || s['left_at'] != null)) s.cast<String, dynamic>(),
      ];

  static List<String> borderHeader(L l) =>
      [l.colCheckpoint, l.colDirection, l.borderArrived, l.borderLeft, l.hoursOnBorder];

  /// One row per crossing: checkpoint, «KZ → UZ», arrived, left, hours (number, for Excel sums).
  static List<List<Object?>> borderRows(Json? route, String lang) => [
        for (final s in crossings(route))
          [
            locName(s['name'], lang),
            '${s['from_country'] ?? s['country_a'] ?? '?'} → ${s['to_country'] ?? s['country_b'] ?? '?'}',
            fmtDateTime(parseTs(s['arrived_at']), lang),
            s['left_at'] == null ? '—' : fmtDateTime(parseTs(s['left_at']), lang),
            _hours(s),
          ],
      ];

  /// Hours at the border as the server counts them (null for an old-build mark without arrival time).
  static double? _hours(Json s) {
    final h = asNum(s['hours']);
    return h == null ? null : (h * 10).round() / 10;
  }

  /// [route]: `trip_route` of the trip, for the borders table (T-9); null leaves the table out.
  static Future<Uint8List> trip(Json r, L l, String lang, {Json? route}) async {
    final theme = await _fonts();
    final trip = (r['trip'] as Map).cast<String, dynamic>();
    final order = (r['order'] as Map).cast<String, dynamic>();
    final client = (r['client'] as Map?)?.cast<String, dynamic>() ?? const {};
    final driver = (r['driver'] as Map?)?.cast<String, dynamic>() ?? const {};
    final truck = (r['truck'] as Map?)?.cast<String, dynamic>() ?? const {};
    final payout = (r['payout'] as Map?)?.cast<String, dynamic>();
    final deposit = (r['deposit'] as Map?)?.cast<String, dynamic>();
    final cars = ((r['cars'] as List?) ?? const []).cast<Map>();
    final events = ((r['events'] as List?) ?? const []).cast<Map>();
    final media = ((r['media'] as List?) ?? const []).cast<Map>();
    final track = (r['track'] as List?) ?? const [];
    final prices = r['prices_enabled'] != false;
    // Review C-5: the client's copy has no queue, citizenship or money, and its link opens the client's trip.
    final forClient = r['for_client'] == true;
    final general = isGeneral(order);
    final unit = order['unit'] as String?;
    final link = '${Config.webAppUrl}/${forClient ? 'client/trip' : 'staff/trips'}/${trip['id']}';
    final doc = pw.Document(theme: theme, title: '${l.reportTrip} ${order['number']}');
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: lang == 'fa' ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      margin: const pw.EdgeInsets.all(28),
      footer: (c) => pw.Text('${l.generatedAt(fmtDateTime(DateTime.now(), lang))} · ${c.pageNumber}/${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
      build: (c) => [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('${l.reportTrip} · ${l.orderTitle('${order['number']}')}',
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.Text('${locName(order['origin_name'], lang)} → ${locName(order['destination_name'], lang)}'),
              pw.Text('${l.status}: ${tripStatusLabel(l, trip['status'] as String?)}'),
            ]),
          ),
          pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: link, width: 70, height: 70),
        ]),
        _h(l.client),
        _kv(l.companyName, '${client['company_name'] ?? ''}'),
        _kv(l.contactName, '${client['contact_name'] ?? ''} ${fmtPhone(client['phone'] as String?)}'),
        _h('${l.driver} / ${l.truck}'),
        _kv(l.fullName, '${driver['full_name'] ?? ''}'),
        _kv(l.phone, fmtPhone(driver['phone'] as String?)),
        if (!forClient) _kv(l.citizenship, '${driver['citizenship'] ?? '—'}'),
        _kv(l.tractorPlate, '${truck['tractor_plate'] ?? ''}'),
        _kv(l.trailerPlate, '${truck['trailer_plate'] ?? ''}'),
        if (truck['body_name'] != null) _kv(l.bodyType, locName(truck['body_name'], lang)),
        if (!forClient) _kv(l.queueNoLabel, '${trip['queue_no'] ?? ''}'),
        if (general) ...[
          _h(l.cargo),
          _kv(l.cargoName, '${order['cargo_name'] ?? ''}'),
          _kv(l.quantity, fmtQty(l, asNum(order['quantity']), unit, lang)),
          _kv(l.plan, fmtQty(l, asNum(trip['planned_qty']), unit, lang)),
          _kv(l.fact, trip['loaded_qty'] == null ? '—' : fmtQty(l, asNum(trip['loaded_qty']), unit, lang)),
          if (order['dangerous'] == true) _kv(l.dangerous, '!'),
          if (tempLine(l, order) != null) _kv(l.temperature, tempLine(l, order)!),
        ],
        if (trip['seal_no'] != null) _kv(l.sealNo, '${trip['seal_no']}'),
        if (!general) _h('${l.cars} (${cars.length})'),
        if (!general)
          pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headers: ['#', l.vin, l.make, l.model, l.year, l.color],
          data: [
            for (final car in cars)
              ['${car['seq']}', '${car['vin']}', '${car['make'] ?? ''}', '${car['model'] ?? ''}', '${car['year'] ?? ''}',
                '${car['color'] ?? ''}'],
          ],
        ),
        _h(l.timeline),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headers: [l.when, l.status, 'GPS', l.comment],
          data: [
            for (final e in events)
              [
                fmtDateTime(parseTs(e['at']), lang),
                e['type'] == 'border' ? l.borderEvent('${e['country']}') : tripStatusLabel(l, e['status'] as String?),
                e['lat'] == null ? '' : '${(e['lat'] as num).toStringAsFixed(4)}, ${(e['lon'] as num).toStringAsFixed(4)}',
                '${e['note'] ?? ''}',
              ],
          ],
        ),
        if (route != null) ...[
          _h(l.bordersTitle),
          if (crossings(route).isEmpty)
            pw.Text(l.noBordersYet, style: const pw.TextStyle(color: PdfColors.grey700))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: borderHeader(l),
              data: [
                for (final row in borderRows(route, lang))
                  [for (final v in row) v is double ? fmtNum(v, lang) : '${v ?? '—'}'],
              ],
            ),
        ],
        _h('${l.track} · ${l.countPoints('${track.length}')}'),
        _trackSketch(track),
        _h('${l.videos} · ${l.waybillPhotos}'),
        for (final m in media)
          pw.Text('• ${switch (m['kind']) {
                'loading_video' => l.loadingVideo,
                'unloading_video' => l.unloadingVideo,
                'loading_waybill' => l.loadingWaybill,
                'unloading_waybill' => l.unloadingWaybill,
                _ => l.disputePhoto,
              }}'
              ' · ${fmtDateTime(parseTs(m['recorded_at']), lang)}'
              '${m['lat'] == null ? '' : ' · ${(m['lat'] as num).toStringAsFixed(4)}, ${(m['lon'] as num).toStringAsFixed(4)}'}'),
        pw.Text(link, style: const pw.TextStyle(fontSize: 8, color: PdfColors.blue700)),
        _h(l.acceptTrip),
        _kv(l.status, trip['client_decision'] == null
            ? '—'
            : (trip['client_decision'] == 'accepted' ? l.decisionAccepted : l.decisionRejected)),
        if (trip['client_comment'] != null) _kv(l.comment, '${trip['client_comment']}'),
        if (trip['dispute_resolution'] != null) _kv(l.resolution, '${trip['dispute_resolution']}'),
        if (!forClient) ...[
        _h(l.finance),
        if (prices) _kv(l.rate, fmtMoney(asNum(trip['rate']), lang)),
        _kv(l.deposit, '${fmtMoney(asNum(deposit?['amount']), lang)} · ${depositStatusLabel(l, deposit?['status'] as String?)}'),
        if (payout != null && prices)
          _kv(l.toPay, '${fmtMoney(asNum(payout['total']), lang)} · ${payoutStatusLabel(l, payout['status'] as String?)}'),
        if (payout != null && !prices)
          _kv(l.payouts, payout['settled_at'] != null || payout['status'] == 'paid' ? l.payoutSettled : l.payoutToPay),
        ],
      ],
    ));
    return doc.save();
  }

  static Future<Uint8List> order(Json r, L l, String lang) async {
    final theme = await _fonts();
    final order = (r['order'] as Map).cast<String, dynamic>();
    final client = (r['client'] as Map?)?.cast<String, dynamic>() ?? const {};
    final trips = ((r['trips'] as List?) ?? const []).cast<Map>();
    final prices = r['prices_enabled'] != false;
    final general = isGeneral(order);
    final unit = order['unit'] as String?;
    final doc = pw.Document(theme: theme, title: '${l.reportOrder} ${order['number']}');
    num total = 0;
    for (final t in trips) {
      total += asNum(t['rate']) ?? 0;
    }
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      textDirection: lang == 'fa' ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      margin: const pw.EdgeInsets.all(28),
      footer: (c) => pw.Text('${l.generatedAt(fmtDateTime(DateTime.now(), lang))} · ${c.pageNumber}/${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
      build: (c) => [
        pw.Text('${l.reportOrder} · ${l.orderTitle('${order['number']}')}',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        _kv(l.client, '${client['company_name'] ?? ''}'),
        _kv(l.route, '${locName(order['origin_name'], lang)} → ${locName(order['destination_name'], lang)}'),
        _kv(l.loadingAt, fmtDateTime(parseTs(order['loading_at']), lang)),
        _kv(l.status, orderStatusLabel(l, order['status'] as String?)),
        if (general)
          _kv(l.cargo, '${order['cargo_name'] ?? ''} · ${fmtQty(l, asNum(order['quantity']), unit, lang)}')
        else
          _kv(l.cars, '${order['cars_count']} · ${l.unassignedCars('${r['unassigned_cars']}')}'),
        if (prices)
          _kv(general ? l.ratePerUnit : l.ratePerCar, fmtMoney(asNum(order['rate_per_unit']), lang)),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headers: ['#', l.driver, l.phone, l.truck, general ? '${l.plan} / ${l.fact}, ${unitLabel(l, unit)}' : l.cars,
            l.status, l.loadingAt, l.delivered, l.acceptTrip, if (prices) l.rate, l.payoutPaid],
          data: [
            for (final t in trips)
              [
                '${t['queue_no'] ?? ''}',
                '${t['driver_name'] ?? ''}',
                fmtPhone(t['driver_phone'] as String?),
                '${t['plate'] ?? ''}',
                general
                    ? '${fmtNum(asNum(t['planned_qty']), lang)} / ${t['loaded_qty'] == null ? '—' : fmtNum(asNum(t['loaded_qty']), lang)}'
                    : '${t['cars']}',
                tripStatusLabel(l, t['status'] as String?),
                fmtDateTime(parseTs(t['loaded_at']), lang),
                fmtDateTime(parseTs(t['unloaded_at']), lang),
                t['client_decision'] == null ? '—' : (t['client_decision'] == 'accepted' ? l.decisionAccepted : l.decisionRejected),
                if (prices) fmtMoney(asNum(t['rate']), lang),
                t['payout_status'] == null ? '—' : payoutStatusLabel(l, t['payout_status'] as String?),
              ],
          ],
        ),
        pw.SizedBox(height: 8),
        if (prices)
          pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('${l.total}: ${fmtMoney(total, lang)}')),
      ],
    ));
    return doc.save();
  }
}
