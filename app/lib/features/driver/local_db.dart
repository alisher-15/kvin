import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// On-device buffer for the driver (BR-28): GPS points and queued actions survive
/// no-network zones and app restarts. Keeps >= 7 days of points (TZ 9.1).
class LocalDb {
  LocalDb._(this.db);
  final Database db;

  static LocalDb? _instance;

  static Future<LocalDb> open() async {
    if (_instance != null) return _instance!;
    final path = p.join(await getDatabasesPath(), 'avtovoz_driver.db');
    // v2: points.mck = the OS reports a mock-location app (review S-7)
    final db = await openDatabase(path, version: 2, onUpgrade: (db, from, _) async {
      if (from < 2) await db.execute('alter table points add column mck integer');
    }, onCreate: (db, _) async {
      await db.execute('''
        create table points (
          id integer primary key autoincrement,
          trip_id text not null,
          t text not null,
          lat real not null, lon real not null,
          acc real, spd real, hdg real, bat integer, mck integer
        )''');
      await db.execute('create index points_trip on points(trip_id, id)');
      await db.execute('''
        create table outbox (
          id integer primary key autoincrement,
          kind text not null,          -- status | border | media
          trip_id text not null,
          payload text not null,
          created_at text not null,
          attempts integer not null default 0,
          last_error text
        )''');
      await db.execute('create table kv (k text primary key, v text)');
    });
    return _instance = LocalDb._(db);
  }

  // -------------------------------------------------------------- points
  Future<void> addPoint(String tripId, Map<String, Object?> point) =>
      db.insert('points', {'trip_id': tripId, ...point});

  Future<List<Map<String, Object?>>> pendingPoints(String tripId, {int limit = 500}) =>
      db.query('points', where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'id', limit: limit);

  Future<List<String>> tripsWithPoints() async =>
      (await db.rawQuery('select distinct trip_id from points')).map((r) => r['trip_id'] as String).toList();

  Future<void> deletePoints(List<int> ids) async {
    if (ids.isEmpty) return;
    await db.delete('points', where: 'id in (${List.filled(ids.length, '?').join(',')})', whereArgs: ids);
  }

  Future<void> deleteTripPoints(String tripId) => db.delete('points', where: 'trip_id = ?', whereArgs: [tripId]);

  Future<int> pointsCount() async => Sqflite.firstIntValue(await db.rawQuery('select count(*) from points')) ?? 0;

  // -------------------------------------------------------------- outbox
  Future<void> enqueue(String kind, String tripId, Map<String, Object?> payload) => db.insert('outbox', {
        'kind': kind,
        'trip_id': tripId,
        'payload': jsonEncode(payload),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });

  Future<List<Map<String, Object?>>> outbox() => db.query('outbox', orderBy: 'id');

  Future<int> outboxCount([String? tripId]) async => Sqflite.firstIntValue(await db.rawQuery(
          tripId == null ? 'select count(*) from outbox' : 'select count(*) from outbox where trip_id = ?',
          tripId == null ? null : [tripId])) ??
      0;

  Future<void> removeOutbox(int id) => db.delete('outbox', where: 'id = ?', whereArgs: [id]);

  Future<void> markOutboxError(int id, String error) =>
      db.rawUpdate('update outbox set attempts = attempts + 1, last_error = ? where id = ?', [error, id]);

  // -------------------------------------------------------------- kv
  Future<String?> get(String k) async {
    final r = await db.query('kv', where: 'k = ?', whereArgs: [k]);
    return r.isEmpty ? null : r.first['v'] as String?;
  }

  Future<void> set(String k, String? v) async {
    if (v == null) {
      await db.delete('kv', where: 'k = ?', whereArgs: [k]);
    } else {
      await db.insert('kv', {'k': k, 'v': v}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}
