import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';

import 'format.dart';

/// In-app rendering of notifications (same JSON as the push Edge Function).
class NotificationTexts {
  static Map<String, dynamic>? _texts;

  static Future<void> load() async {
    _texts ??= jsonDecode(await rootBundle.loadString('assets/notifications.json')) as Map<String, dynamic>;
  }

  static (String, String) render(String type, Map<String, dynamic> params, String lang) {
    final entry = _texts?[type] as Map<String, dynamic>?;
    if (entry == null) return (type, '');
    final pair = (entry[lang] ?? entry['ru']) as List;
    String fill(String s) => s.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => _format(m[1]!, params[m[1]], lang));
    return (fill(pair[0] as String), fill(pair[1] as String));
  }

  static String _format(String key, dynamic v, String lang) {
    if (v == null) return '';
    if (key == 'loading_at' || key == 'expires_at') {
      final d = DateTime.tryParse(v.toString());
      if (d != null) return v.toString().contains('T') ? fmtDateTime(d, lang) : fmtDate(d, lang);
    }
    if (key == 'amount' && v is num) return NumberFormat.decimalPattern(lang).format(v);
    return locName(v, lang);
  }
}
