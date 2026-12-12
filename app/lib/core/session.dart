import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'supa.dart';

class Profile {
  Profile(this.json);
  final Json json;
  String get id => json['id'] as String;
  String get role => json['role'] as String;
  String? get phone => json['phone'] as String?;
  String? get email => json['email'] as String?;
  String? get fullName => json['full_name'] as String?;
  String get language => (json['language'] as String?) ?? 'ru';
  String get status => json['status'] as String;
  String? get clientId => json['client_id'] as String?;
  /// The driver still has the temporary password from the dispatcher.
  bool get mustChangePassword => json['must_change_password'] == true;
  bool get isStaff => role == 'dispatcher' || role == 'admin';
  bool get isAdmin => role == 'admin';
}

final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('overridden in main'));

/// Emits on every sign-in / sign-out / token refresh.
final authChangesProvider = StreamProvider<AuthState>((ref) => sb.auth.onAuthStateChange);

final sessionProvider = Provider<Session?>((ref) {
  ref.watch(authChangesProvider);
  return sb.auth.currentSession;
});

final profileProvider = FutureProvider<Profile?>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return null;
  final row = await sb.from('profiles').select().eq('id', session.user.id).maybeSingle();
  return row == null ? null : Profile(row);
});

/// UI language: explicit user choice (stored locally) > profile language > Russian.
class LocaleController extends Notifier<Locale> {
  static const _key = 'locale';

  @override
  Locale build() {
    final saved = ref.read(sharedPrefsProvider).getString(_key);
    if (saved != null) return Locale(saved);
    final profile = ref.watch(profileProvider).value;
    return Locale(profile?.language ?? 'ru');
  }

  Future<void> set(String lang) async {
    if (!Config.languages.contains(lang)) return;
    state = Locale(lang);
    await ref.read(sharedPrefsProvider).setString(_key, lang);
    if (sb.auth.currentSession != null) {
      unawaited(rpc('set_my_language', {'p_language': lang}).then((_) {}, onError: (_) {}));
    }
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale>(LocaleController.new);

/// Key/value settings table (deposit, hold minutes, payment details...).
final settingsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  ref.watch(sessionProvider);
  if (sb.auth.currentSession == null) return {};
  final data = rows(await sb.from('settings').select('key, value'));
  return {for (final r in data) r['key'] as String: r['value']};
});

/// New order scenario (setting `order_mode`): the first driver to take an order
/// carries it; no reserve. `queue` is the old scenario (queue by receipts + reserve).
bool isFirstCome(Map<String, dynamic> settings) => settings['order_mode'] != 'queue';

/// Unread notifications counter (Realtime stream of own notifications).
final notificationsStreamProvider = StreamProvider<List<Json>>((ref) {
  final session = ref.watch(sessionProvider);
  if (session == null) return Stream.value(const []);
  return sb
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', session.user.id)
      .order('created_at', ascending: false)
      .limit(100);
});

final unreadCountProvider = Provider<int>((ref) {
  final list = ref.watch(notificationsStreamProvider).value ?? const [];
  return list.where((n) => n['read_at'] == null).length;
});
