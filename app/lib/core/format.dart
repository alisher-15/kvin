import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';

/// Picks a value from a {ru, kk, en, fa} JSON map.
String locName(dynamic json, String lang) {
  if (json is Map) {
    // Persian falls back to English rather than Cyrillic (towns are often named in ru/kk/en only).
    final v = json[lang] ?? (lang == 'fa' ? json['en'] : null) ?? json['ru'] ?? (json.values.isNotEmpty ? json.values.first : null);
    return v?.toString() ?? '';
  }
  return json?.toString() ?? '';
}

String fmtDateTime(DateTime? d, String locale) =>
    d == null ? '—' : DateFormat('dd.MM.yyyy HH:mm', locale).format(d.toLocal());

String fmtDate(DateTime? d, String locale) => d == null ? '—' : DateFormat('dd.MM.yyyy', locale).format(d.toLocal());

String fmtMoney(num? v, String locale, [String currency = 'KZT']) {
  if (v == null) return '—';
  final sign = currency == 'KZT' ? '₸' : currency;
  return '${NumberFormat.decimalPattern(locale).format(v)} $sign';
}

/// "Updated N min ago", or null when there is no fix yet (so no orphan "—").
String? updatedLine(L l, DateTime? t) => t == null ? null : l.updatedAgo(ago(l, t));

String ago(L l, DateTime? t) {
  if (t == null) return '—';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return l.justNow;
  if (d.inMinutes < 60) return l.minutesAgo('${d.inMinutes}');
  if (d.inHours < 48) return l.hoursAgo('${d.inHours}');
  return l.daysAgo('${d.inDays}');
}

String fmtDuration(Duration d) {
  if (d.isNegative) return '0:00';
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Display phone as +7 700 000 00 00 (digits only in DB). The leading LRM keeps
/// the "+" in front when the surrounding text is right-to-left (Persian).
String fmtPhone(String? digits) {
  if (digits == null || digits.isEmpty) return '—';
  final d = digits.replaceAll(RegExp(r'\D'), '');
  if (d.length == 11 && d.startsWith('7')) {
    return '\u200E+7 ${d.substring(1, 4)} ${d.substring(4, 7)} ${d.substring(7, 9)} ${d.substring(9)}';
  }
  return '\u200E+$d';
}

const countryCodes = ['KZ', 'UZ', 'KG', 'TM', 'IR', 'CN', 'RU', 'TJ', 'AZ', 'GE', 'TR', 'AF'];

/// Digits of a phone typed by hand ("+7 (700) 123-45-67" -> "77001234567").
/// An 11-digit number that starts with 8 is the local form of +7 ("8 700 ..."),
/// same rule as app.normalize_driver_phone, so both forms give one login.
String phoneDigits(String text) {
  final d = text.replaceAll(RegExp(r'\D'), '');
  return d.length == 11 && d.startsWith('8') ? '7${d.substring(1)}' : d;
}

/// Same rule as app.normalize_driver_phone in the database: 10–15 digits,
/// and a +7 (Kazakhstan/Russia) number has exactly 11, otherwise a typo
/// would silently point at someone else.
bool isValidPhoneDigits(String d) => d.length >= 10 && d.length <= 15 && (!d.startsWith('7') || d.length == 11);

/// D-5: phone mask while typing: "+7 700 123 45 67" for +7 numbers, "+digits" otherwise.
class PhoneInputFormatter extends TextInputFormatter {
  const PhoneInputFormatter();

  static String format(String text) {
    var d = phoneDigits(text);
    if (d.isEmpty) return '+';
    if (!d.startsWith('7')) return '+${d.length > 15 ? d.substring(0, 15) : d}';
    if (d.length > 11) d = d.substring(0, 11);
    final b = StringBuffer('+7');
    var i = 1;
    for (final g in const [3, 3, 2, 2]) {
      if (i >= d.length) break;
      final end = (i + g).clamp(0, d.length);
      b.write(' ${d.substring(i, end)}');
      i = end;
    }
    return b.toString();
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = format(newValue.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
