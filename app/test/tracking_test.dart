// Tracking (docs/TRACKING_DESIGN.md): client stages, status tones, country names,
// route text helpers and the tracking-link error codes in 4 languages.
import 'package:avtovoz/core/errors.dart';
import 'package:avtovoz/core/format.dart';
import 'package:avtovoz/core/labels.dart';
import 'package:avtovoz/features/common/route_widgets.dart';
import 'package:avtovoz/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

const langs = ['ru', 'kk', 'en', 'fa'];
const stages = ['searching', 'found', 'to_loading', 'in_transit', 'at_border', 'unloading', 'delivered', 'cancelled'];

void main() {
  setUpAll(() async {
    for (final lang in langs) {
      await initializeDateFormatting(lang);
    }
  });

  group('client stages (G-2)', () {
    for (final lang in langs) {
      test('$lang: every client stage has its own text', () async {
        final l = await L.delegate.load(Locale(lang));
        final texts = <String>{};
        for (final s in stages) {
          final t = clientStageLabel(l, s);
          expect(t.trim(), isNotEmpty, reason: '$lang $s');
          expect(t, isNot(s), reason: '$lang $s is not translated');
          texts.add(t);
        }
        expect(texts, hasLength(stages.length), reason: '$lang: two stages share a text');
      });
    }

    test('unknown stage falls back to the code, null to a dash', () async {
      final l = await L.delegate.load(const Locale('ru'));
      expect(clientStageLabel(l, 'something_new'), 'something_new');
      expect(clientStageLabel(l, null), '—');
    });

    test('stage derived from the trip status on servers without client_stage', () {
      expect(tripClientStage({'client_stage': 'at_border', 'status': 'in_transit'}), 'at_border');
      expect(tripClientStage({'status': 'formed'}), 'found');
      expect(tripClientStage({'status': 'at_loading'}), 'to_loading');
      expect(tripClientStage({'status': 'in_transit'}), 'in_transit');
      expect(tripClientStage({'status': 'arrived'}), 'unloading');
      for (final s in ['unloaded', 'closed', 'disputed']) {
        expect(tripClientStage({'status': s}), 'delivered', reason: s);
      }
      expect(tripClientStage({'status': 'cancelled'}), 'cancelled');
    });

    test('stage derived from the order status on servers without client_stage', () {
      expect(orderClientStage({'client_stage': 'unloading', 'status': 'in_progress'}), 'unloading');
      expect(orderClientStage({'status': 'published', 'trips_count': 0}), 'searching');
      expect(orderClientStage({'status': 'published', 'trips_count': 2}), 'found');
      expect(orderClientStage({'status': 'in_progress'}), 'in_transit');
      expect(orderClientStage({'status': 'completed'}), 'delivered');
      expect(orderClientStage({'status': 'cancelled'}), 'cancelled');
    });
  });

  group('tones (G-1)', () {
    test('stage tone: moving is blue, delivered green, cancelled grey', () {
      for (final s in ['searching', 'found', 'to_loading', 'in_transit', 'at_border', 'unloading']) {
        expect(stageTone(s), Tone.moving, reason: s);
      }
      expect(stageTone('delivered'), Tone.done);
      expect(stageTone('cancelled'), Tone.neutral);
      expect(stageTone(null), Tone.neutral);
    });

    test('trip tone depends on whose move it is', () {
      expect(tripTone('driver', 'in_transit'), Tone.you);
      expect(tripTone('client', 'in_transit'), Tone.moving);
      expect(tripTone('dispatcher', 'in_transit'), Tone.moving);
      expect(tripTone('client', 'unloaded'), Tone.you, reason: 'the client has to accept');
      expect(tripTone('admin', 'unloaded'), Tone.moving);
      expect(tripTone('client', 'disputed'), Tone.problem);
      expect(tripTone('driver', 'closed'), Tone.done);
      expect(tripTone('client', 'cancelled'), Tone.neutral);
    });

    test('no GPS for too long turns a moving trip into a problem (K-5)', () {
      expect(tripTone('client', 'in_transit', stale: true), Tone.problem);
      expect(tripTone('dispatcher', 'arrived', stale: true), Tone.problem);
      expect(tripTone('client', 'formed', stale: true), Tone.moving, reason: 'not started yet: no GPS expected');
      expect(tripTone('client', 'closed', stale: true), Tone.done);
    });

    test('order and booking tones', () {
      expect(orderTone('dispatcher', 'draft'), Tone.you);
      expect(orderTone('client', 'draft'), Tone.neutral);
      expect(orderTone('driver', 'published'), Tone.you);
      expect(orderTone('client', 'published'), Tone.moving);
      expect(orderTone('client', 'completed'), Tone.done);
      expect(bookingTone('driver', 'hold'), Tone.you);
      expect(bookingTone('dispatcher', 'on_review'), Tone.you);
      expect(bookingTone('driver', 'on_review'), Tone.moving);
      expect(bookingTone('dispatcher', 'no_show'), Tone.problem);
    });

    test('each tone has its own colour', () {
      expect(Tone.values.map(toneColor).toSet(), hasLength(Tone.values.length));
    });
  });

  group('country names (V-1, K-2)', () {
    test('the region has 12 country codes', () {
      expect(countryCodes, hasLength(12));
      expect(countryCodes.toSet(), hasLength(12));
    });

    for (final lang in langs) {
      test('$lang: all 12 countries have a localized name', () async {
        final l = await L.delegate.load(Locale(lang));
        final names = <String>{};
        for (final c in countryCodes) {
          final n = countryName(l, c);
          expect(n.trim(), isNotEmpty, reason: '$lang $c');
          expect(n, isNot(c), reason: '$lang $c is not translated');
          names.add(n);
        }
        expect(names, hasLength(12), reason: '$lang: two countries share a name');
        expect(countryName(l, 'uz'), countryName(l, 'UZ'), reason: 'case-insensitive');
      });
    }

    test('unknown code stays as it is, null is a dash', () async {
      final l = await L.delegate.load(const Locale('en'));
      expect(countryName(l, 'XX'), 'XX');
      expect(countryName(l, null), '—');
    });
  });

  group('route text helpers', () {
    test('direction stays left-to-right inside Persian text', () {
      final d = countryDir('KZ', 'UZ');
      expect(d, contains('KZ → UZ'));
      expect(d.startsWith('\u2066') && d.endsWith('\u2069'), isTrue);
      expect(countryDir(null, 'TM'), contains('? → TM'));
    });

    test('stop direction: actual crossing first, planned otherwise', () {
      expect(stopDir({'country_a': 'KZ', 'country_b': 'UZ'}), ('KZ', 'UZ'));
      expect(stopDir({'country_a': 'KZ', 'country_b': 'UZ', 'from_country': 'UZ', 'to_country': 'KZ'}), ('UZ', 'KZ'));
    });

    for (final lang in langs) {
      test('$lang: hours on the border, ETA and next stop', () async {
        final l = await L.delegate.load(Locale(lang));
        expect(fmtHours(l, null, lang), '—');
        expect(fmtHours(l, 0.5, lang), isNotEmpty);
        expect(fmtHours(l, 5, lang), isNot(fmtHours(l, 0.5, lang)));
        expect(etaLine(l, lang, null), isNull, reason: 'ETA off => no line');
        expect(etaLine(l, lang, {'from': '2026-12-14T10:00:00Z', 'to': '2026-12-15T10:00:00Z'}), isNotEmpty);
        final route = {
          'destination': {
            'name': {'ru': 'Мешхед', 'en': 'Mashhad'},
          },
          'stops': [
            {
              'state': 'passed',
              'name': {'ru': 'Нур Жолы'},
              'country_a': 'CN',
              'country_b': 'KZ',
            },
            {
              'state': 'next',
              'name': {'ru': 'Жибек Жолы', 'en': 'Zhibek Zholy'},
              'country_a': 'KZ',
              'country_b': 'UZ',
            },
          ],
        };
        final next = nextStopLine(l, lang, route)!;
        expect(next, contains('KZ → UZ'));
        expect(nextStopLine(l, lang, {'destination': route['destination'], 'stops': []}), isNotEmpty);
        expect(nextStopLine(l, lang, null), isNull);
      });

      test('$lang: where now and border lines', () async {
        final l = await L.delegate.load(Locale(lang));
        expect(whereNowLine(l, lang, {'status': 'formed'}), isNull, reason: 'no position yet');
        final at = DateTime.now().subtract(const Duration(minutes: 20)).toUtc().toIso8601String();
        final fresh = whereNowLine(l, lang, {
          'last_point_at': at,
          'stale': false,
          'near_city': {
            'name': {'ru': 'Мары', 'en': 'Mary'},
            'country_code': 'TM',
            'km': 4,
          },
        })!;
        expect(fresh, contains(countryName(l, 'TM')));
        final stale = whereNowLine(l, lang, {
          'last_point_at': at,
          'stale': true,
          'near_city': {
            'name': {'ru': 'Мары', 'en': 'Mary'},
            'country_code': 'TM',
            'km': 4,
          },
        })!;
        expect(stale, isNot(fresh), reason: 'no signal reads differently');
        final border = borderLine(l, lang, {
          'country': 'UZ',
          'checkpoint_name': {'ru': 'Жибек Жолы'},
          'at': at,
        });
        expect(border, contains(countryName(l, 'UZ')));
        expect(border, contains('Жибек Жолы'));
      });
    }
  });

  group('tracking link errors (T-6)', () {
    for (final lang in langs) {
      test('$lang: LINK_INVALID and LINK_EXPIRED have their own texts', () async {
        final l = await L.delegate.load(Locale(lang));
        final invalid = codeText(l, 'LINK_INVALID');
        final expired = codeText(l, 'LINK_EXPIRED');
        expect(invalid, isNot(l.errorGeneric));
        expect(expired, isNot(l.errorGeneric));
        expect(invalid, isNot(expired));
      });
    }
  });
}
