import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../api/api_client.dart';

/// One queued operation. `status` is what the SERVER told us, never a guess:
/// pending (not yet confirmed), synced (server confirmed), conflict, failed (rejected), blocked.
class OutboxOp {
  final String opUuid;
  final String type;
  final String label;
  final Map<String, dynamic> data;
  final String? dependsOn;
  String status;
  String? code;
  String? message;
  final String createdAt;
  OutboxOp(this.opUuid, this.type, this.label, this.data, this.dependsOn, this.status, this.code, this.message, this.createdAt);

  factory OutboxOp.fromRow(Map<String, Object?> r) => OutboxOp(
      "${r['op_uuid']}", "${r['type']}", "${r['label']}", Map<String, dynamic>.from(jsonDecode("${r['data']}")),
      r['depends_on'] as String?, "${r['status']}", r['code'] as String?, r['message'] as String?, "${r['created_at']}");

  /// image ops keep a file path locally and are base64-encoded only when sent
  Future<Map<String, dynamic>> payload() async {
    final d = Map<String, dynamic>.from(data);
    final path = d.remove('image_path');
    if (path != null) d['image_base64'] = base64Encode(await File("$path").readAsBytes());
    return d;
  }
}

class SubmitResult {
  final bool saved; // server confirmed
  final bool queued; // kept locally, waiting for a connection
  final String? code;
  final String? message;
  final Map? details;
  const SubmitResult(this.saved, this.queued, [this.code, this.message, this.details]);
}

/// Durable offline outbox (SQLite) plus a cache of assigned hives. Cleared on logout.
class Outbox extends ChangeNotifier {
  static final Outbox instance = Outbox._();
  Outbox._();

  Database? _db;
  bool _syncing = false;
  StreamSubscription? _sub;
  String? lastSyncAt;
  String? lastError;
  bool get syncing => _syncing;

  Future<Database> _open() async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'ehms_outbox.db');
    _db = await openDatabase(path, version: 1, onCreate: (db, v) async {
      await db.execute('CREATE TABLE outbox (op_uuid TEXT PRIMARY KEY, user_id INTEGER, type TEXT, label TEXT, data TEXT, depends_on TEXT, '
          'status TEXT, code TEXT, message TEXT, created_at TEXT, seq INTEGER)');
      await db.execute('CREATE TABLE hive_cache (uuid TEXT PRIMARY KEY, user_id INTEGER, qr TEXT, json TEXT)');
    });
    // anything left "sending" by a crash or restart is simply not confirmed yet
    await _db!.update('outbox', {'status': 'pending'}, where: "status='sending'");
    return _db!;
  }

  int get _uid => ApiClient.instance.session?.id ?? 0;

  void startAutoSync() {
    _sub ??= Connectivity().onConnectivityChanged.listen((r) {
      if (r.any((e) => e != ConnectivityResult.none)) sync();
    });
  }

  Future<List<OutboxOp>> list() async {
    final db = await _open();
    final rows = await db.query('outbox', where: 'user_id=?', whereArgs: [_uid], orderBy: 'seq');
    return rows.map(OutboxOp.fromRow).toList();
  }

  Future<int> unsyncedCount() async {
    final db = await _open();
    return Sqflite.firstIntValue(await db.rawQuery("select count(*) from outbox where user_id=? and status<>'synced'", [_uid])) ?? 0;
  }

  Future<Directory> _photoDir() async {
    final d = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'outbox_photos'));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Copies a picked photo into private app storage so it survives until it is synced.
  Future<String> keepPhoto(String sourcePath, String imageUuid) async {
    final dest = p.join((await _photoDir()).path, "$imageUuid${p.extension(sourcePath)}");
    await File(sourcePath).copy(dest);
    return dest;
  }

  static Map<String, dynamic> op(String type, Map<String, dynamic> data, String label, {String? dependsOn, String? opUuid}) =>
      {'op_uuid': opUuid ?? ApiClient.newIdempotencyKey(), 'type': type, 'data': data, 'label': label, if (dependsOn != null) 'depends_on': dependsOn};

  /// Tries to send the operations now. A definitive server answer other than "applied" is returned to the form
  /// (nothing is stored, the user can fix it). Only when the server cannot be reached are the operations kept.
  Future<SubmitResult> submit(List<Map<String, dynamic>> ops) async {
    try {
      final results = await _push(ops);
      for (final r in results) {
        final s = r['status'];
        if (s == 'rejected' || s == 'conflict') {
          return SubmitResult(false, false, "${r['code']}", "${r['message']}", r['details'] is Map ? r['details'] as Map : null);
        }
        if (s == 'error' || s == 'blocked') return await _enqueue(ops);
      }
      _cleanupPhotos(ops);
      return const SubmitResult(true, false);
    } on ApiException catch (e) {
      if (e.status == 0 || e.status >= 500) return await _enqueue(ops);
      return SubmitResult(false, false, e.code, e.message);
    }
  }

  Future<List<Map>> _push(List<Map<String, dynamic>> ops) async {
    final out = <Map<String, dynamic>>[];
    for (final o in ops) {
      final d = Map<String, dynamic>.from(o['data'] as Map);
      final path = d.remove('image_path');
      if (path != null) d['image_base64'] = base64Encode(await File("$path").readAsBytes());
      out.add({'op_uuid': o['op_uuid'], 'type': o['type'], 'data': d, if (o['depends_on'] != null) 'depends_on': o['depends_on']});
    }
    final r = await ApiClient.instance.request("POST", "/v1/sync/push", body: {'ops': out});
    return ((r['data']['results']) as List).cast<Map>();
  }

  Future<SubmitResult> _enqueue(List<Map<String, dynamic>> ops) async {
    final db = await _open();
    final seq = DateTime.now().microsecondsSinceEpoch;
    var i = 0;
    for (final o in ops) {
      await db.insert('outbox', {
        'op_uuid': o['op_uuid'], 'user_id': _uid, 'type': o['type'], 'label': o['label'], 'data': jsonEncode(o['data']),
        'depends_on': o['depends_on'], 'status': 'pending', 'created_at': DateTime.now().toUtc().toIso8601String(), 'seq': seq + i++,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    notifyListeners();
    return const SubmitResult(false, true);
  }

  void discardLocalPhoto(String path) {
    File(path).delete().catchError((_) => File(path));
  }

  void _cleanupPhotos(List<Map<String, dynamic>> ops) {
    for (final o in ops) {
      final path = (o['data'] as Map)['image_path'];
      if (path != null) File("$path").delete().catchError((_) => File("$path"));
    }
  }

  /// Sends everything pending, oldest first, in batches. Safe to call repeatedly: the server dedupes by operation id.
  Future<void> sync() async {
    if (_syncing) return;
    _syncing = true;
    lastError = null;
    notifyListeners();
    try {
      final db = await _open();
      while (true) {
        final rows = await db.query('outbox', where: "user_id=? and status='pending'", whereArgs: [_uid], orderBy: 'seq', limit: 40);
        if (rows.isEmpty) break;
        final ops = rows.map(OutboxOp.fromRow).toList();
        final send = <Map<String, dynamic>>[];
        for (final o in ops) {
          send.add({'op_uuid': o.opUuid, 'type': o.type, 'data': await o.payload(), if (o.dependsOn != null) 'depends_on': o.dependsOn});
        }
        final List<Map> results;
        try {
          final r = await ApiClient.instance.request("POST", "/v1/sync/push", body: {'ops': send});
          results = ((r['data']['results']) as List).cast<Map>();
        } on ApiException catch (e) {
          lastError = e.status == 401 ? 'Session expired. Log in again to sync.' : e.status == 403 ? 'You are no longer allowed to sync.' : e.message;
          break;
        }
        var progressed = false;
        for (final r in results) {
          final id = "${r['op_uuid']}";
          final s = "${r['status']}";
          if (s == 'applied' || s == 'replayed') {
            final op = ops.firstWhere((o) => o.opUuid == id);
            final path = op.data['image_path'];
            if (path != null) File("$path").delete().catchError((_) => File("$path"));
            await db.delete('outbox', where: 'op_uuid=?', whereArgs: [id]);
            progressed = true;
          } else if (s == 'conflict' || s == 'rejected') {
            await db.update('outbox', {'status': s == 'conflict' ? 'conflict' : 'failed', 'code': r['code'], 'message': r['message']}, where: 'op_uuid=?', whereArgs: [id]);
            progressed = true;
          }
        }
        if (!progressed) break; // blocked or temporary error: wait for the next attempt
      }
      lastSyncAt = DateTime.now().toIso8601String();
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  /// Puts a failed operation back in the queue (for example after permissions or data were fixed on the server).
  Future<void> retry(String opUuid) async {
    final db = await _open();
    await db.update('outbox', {'status': 'pending', 'code': null, 'message': null}, where: 'op_uuid=?', whereArgs: [opUuid]);
    notifyListeners();
    sync();
  }

  /// Discarding is explicit and only allowed for operations the server did not accept.
  Future<void> discard(String opUuid) async {
    final db = await _open();
    final rows = await db.query('outbox', where: 'op_uuid=?', whereArgs: [opUuid]);
    if (rows.isEmpty) return;
    final op = OutboxOp.fromRow(rows.first);
    if (op.status != 'conflict' && op.status != 'failed') return;
    final path = op.data['image_path'];
    if (path != null) File("$path").delete().catchError((_) => File("$path"));
    await db.delete('outbox', where: 'op_uuid=?', whereArgs: [opUuid]);
    notifyListeners();
  }

  // ---- assigned-hive cache (only what the server says this user may see) ----

  Future<int> refreshHiveCache() async {
    final db = await _open();
    final all = <Map>[];
    var page = 1;
    while (true) {
      final r = await ApiClient.instance.request("GET", "/v1/sync/bootstrap", query: {'page': '$page', 'per_page': '100'});
      all.addAll((r['data'] as List).cast<Map>());
      if (all.length >= (r['meta']['total'] as int) || (r['data'] as List).isEmpty) break;
      page++;
    }
    await db.transaction((t) async {
      await t.delete('hive_cache', where: 'user_id=?', whereArgs: [_uid]);
      for (final h in all) {
        await t.insert('hive_cache', {'uuid': h['uuid'], 'user_id': _uid, 'qr': h['qr'], 'json': jsonEncode(h)});
      }
    });
    return all.length;
  }

  Future<Map?> cachedHiveByQr(String qr) async {
    final db = await _open();
    final rows = await db.query('hive_cache', where: 'user_id=? and qr=?', whereArgs: [_uid, qr]);
    return rows.isEmpty ? null : jsonDecode("${rows.first['json']}") as Map;
  }

  Future<List<Map>> cachedHives() async {
    final db = await _open();
    final rows = await db.query('hive_cache', where: 'user_id=?', whereArgs: [_uid], orderBy: 'uuid');
    return rows.map((r) => jsonDecode("${r['json']}") as Map).toList();
  }

  /// Logout: sensitive cache and queued photos are removed. The caller must have warned about unsynced records.
  Future<void> clearAll() async {
    final db = await _open();
    await db.delete('outbox');
    await db.delete('hive_cache');
    final d = await _photoDir();
    if (await d.exists()) await d.delete(recursive: true);
    notifyListeners();
  }
}
