import 'package:supabase_flutter/supabase_flutter.dart';

SupabaseClient get sb => Supabase.instance.client;

/// Calls a Postgres RPC function.
Future<dynamic> rpc(String fn, [Map<String, dynamic>? params]) => sb.rpc(fn, params: params);

/// A row of a table/view.
typedef Json = Map<String, dynamic>;

List<Json> rows(dynamic data) => (data as List).cast<Map<String, dynamic>>();

DateTime? parseTs(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

num? asNum(dynamic v) => v == null ? null : (v is num ? v : num.tryParse(v.toString()));
