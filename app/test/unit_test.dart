import 'dart:convert';
import 'dart:io';

import 'package:avtovoz/core/errors.dart';
import 'package:avtovoz/core/format.dart';
import 'package:avtovoz/features/staff/excel_io.dart';
import 'package:avtovoz/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('format', () {
    test('phone is grouped and stays LTR', () {
      expect(fmtPhone('77001234567'), '‎+7 700 123 45 67');
      expect(fmtPhone('989121234567'), '‎+989121234567');
      expect(fmtPhone(null), '—');
    });

    test('localized names fall back to Russian', () {
      expect(locName({'ru': 'Хоргос', 'en': 'Khorgos'}, 'en'), 'Khorgos');
      expect(locName({'ru': 'Хоргос'}, 'fa'), 'Хоргос');
      expect(locName(null, 'ru'), '');
    });

    test('duration as mm:ss', () {
      expect(fmtDuration(const Duration(minutes: 29, seconds: 5)), '29:05');
      expect(fmtDuration(const Duration(hours: 2, minutes: 3, seconds: 4)), '2:03:04');
      expect(fmtDuration(const Duration(seconds: -3)), '0:00');
    });

    test('driver login phone: mask and the same +7 rule as the database', () {
      expect(PhoneInputFormatter.format('77001234567'), '+7 700 123 45 67');
      expect(PhoneInputFormatter.format('+7 (700) 12'), '+7 700 12');
      expect(PhoneInputFormatter.format('+7700123456789'), '+7 700 123 45 67');
      expect(PhoneInputFormatter.format('989121234567'), '+989121234567');
      expect(PhoneInputFormatter.format(''), '+');
      expect(isValidPhoneDigits('77001234567'), isTrue);
      expect(isValidPhoneDigits('7700123456'), isFalse); // +7 with 10 digits: typo
      expect(isValidPhoneDigits('989121234567'), isTrue);
      expect(isValidPhoneDigits('123'), isFalse);
    });
  });

  group('excel', () {
    test('template round-trips through the parser', () {
      final rows = ExcelIo.parseCars(ExcelIo.carTemplate());
      expect(rows, hasLength(1));
      expect(rows.first['vin'], 'LVVDB11B0RD000001');
      expect(rows.first['make'], 'Chery');
      expect(rows.first['year'], '2025');
    });

    test('export produces a readable workbook', () {
      final bytes = ExcelIo.export(['A', 'B'], [
        [1, 'x'],
        [2.5, null],
      ]);
      expect(bytes.length, greaterThan(100));
    });
  });

  group('l10n', () {
    for (final lang in ['ru', 'kk', 'en', 'fa']) {
      test('$lang: every business error code has a text', () async {
        final l = await L.delegate.load(Locale(lang));
        for (final code in ['NO_CAPACITY', 'ALREADY_ENGAGED', 'VIDEO_REQUIRED', 'BOOKING_EXPIRED', 'TRIP_IN_PROGRESS',
                             'BODY_NOT_ALLOWED', 'ADR_REQUIRED', 'WAYBILL_REQUIRED', 'PRICES_DISABLED', 'TOO_MANY_PHOTOS',
                             'NO_CARGO', 'NOT_CARS_ORDER', 'NOT_GENERAL_ORDER', 'MANAGER_NOT_STAFF',
                             'RESERVE_DISABLED', 'FILE_NOT_UPLOADED', 'FILE_TOO_SMALL', 'INVALID_FILE_TYPE',
                             'DELETION_REQUESTED']) {
          expect(codeText(l, code), isNot(l.errorGeneric), reason: '$lang $code');
        }
        expect(codeText(l, 'SOMETHING_NEW'), l.errorGeneric);
      });
    }

    test('notification texts exist in 4 languages with the same placeholders', () {
      final json = jsonDecode(File('assets/notifications.json').readAsStringSync()) as Map<String, dynamic>;
      final ph = RegExp(r'\{(\w+)\}');
      for (final e in json.entries) {
        final ru = (e.value['ru'] as List).join(' ');
        final expected = ph.allMatches(ru).map((m) => m[1]).toSet();
        for (final lang in ['kk', 'en', 'fa']) {
          final t = (e.value[lang] as List).join(' ');
          expect(ph.allMatches(t).map((m) => m[1]).toSet(), expected, reason: '${e.key}.$lang');
        }
      }
    });
  });
}
