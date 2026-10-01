import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/booking_models.dart';

/// The leg the guide is on: the one in progress, else the first not yet done.
/// [isNow] is false when nothing has been started, so the leg is only "next".
class CurrentLeg {
  final int index;
  final bool isNow;
  const CurrentLeg(this.index, this.isNow);
}

CurrentLeg? currentLeg(List<BookingItineraryItem> items) {
  for (var i = 0; i < items.length; i++) {
    if (items[i].progressStatus.trim().toLowerCase() == 'in_progress') {
      return CurrentLeg(i, true);
    }
  }
  for (var i = 0; i < items.length; i++) {
    if (items[i].progressStatus.trim().toLowerCase() != 'done') {
      return CurrentLeg(i, false);
    }
  }
  return null;
}

/// How much the screen can be trusted. A failed refresh is offline however
/// recent the last good one was; otherwise data older than [staleAfter] is
/// stale, because the poll normally runs every 20 seconds.
enum SyncFreshness { live, stale, offline }

SyncFreshness syncFreshness(
  DateTime? lastSynced, {
  required bool failing,
  DateTime? now,
  Duration staleAfter = const Duration(seconds: 90),
}) {
  if (failing) return SyncFreshness.offline;
  if (lastSynced == null) return SyncFreshness.offline;
  final age = (now ?? DateTime.now()).difference(lastSynced);
  return age > staleAfter ? SyncFreshness.stale : SyncFreshness.live;
}

/// "just now", "5 min ago", "3 h ago", "2 d ago".
String syncAgeText(DateTime? lastSynced, {DateTime? now}) {
  if (lastSynced == null) return 'never';
  final age = (now ?? DateTime.now()).difference(lastSynced);
  if (age.inSeconds < 60) return 'just now';
  if (age.inMinutes < 60) return '${age.inMinutes} min ago';
  if (age.inHours < 24) return '${age.inHours} h ago';
  return '${age.inDays} d ago';
}

class CachedTrip {
  final List<dynamic> data;
  final DateTime savedAt;
  const CachedTrip(this.data, this.savedAt);
}

/// The last good copy of a booking, so a guide with no signal still has their
/// itinerary. Kept per booking id and only ever overwritten by a newer
/// successful load.
class GuideTripCache {
  static String _key(String bookingId) => 'guide_booking_v1_$bookingId';

  static Future<void> save(String bookingId, List<dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key(bookingId),
        jsonEncode({'savedAt': DateTime.now().toIso8601String(), 'data': data}),
      );
    } catch (_) {
      // A full or unavailable store must not break the live screen.
    }
  }

  static Future<CachedTrip?> load(String bookingId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(bookingId));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['data'] is! List) return null;
      final savedAt = DateTime.tryParse('${decoded['savedAt']}');
      if (savedAt == null) return null;
      return CachedTrip(List<dynamic>.from(decoded['data'] as List), savedAt);
    } catch (_) {
      return null;
    }
  }
}

/// A progress update the guide made that has not reached the server yet - made
/// with no signal, or when the request could not get through. Sent later, in
/// the order it was made, and stamped with when the guide actually did it.
class PendingProgress {
  final String id;
  final String destinationId;
  final int destinationIndex;
  final String status; // in_progress | done
  final String notes;
  final DateTime occurredAt;

  const PendingProgress({
    required this.id,
    required this.destinationId,
    required this.destinationIndex,
    required this.status,
    required this.notes,
    required this.occurredAt,
  });

  factory PendingProgress.now({
    required String destinationId,
    required int destinationIndex,
    required String status,
    required String notes,
    DateTime? at,
  }) {
    final when = at ?? DateTime.now();
    return PendingProgress(
      id: '${when.microsecondsSinceEpoch}_${destinationId}_$status',
      destinationId: destinationId,
      destinationIndex: destinationIndex,
      status: status,
      notes: notes,
      occurredAt: when,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'destinationId': destinationId,
        'destinationIndex': destinationIndex,
        'status': status,
        'notes': notes,
        'occurredAt': occurredAt.toIso8601String(),
      };

  static PendingProgress? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = DateTime.tryParse('${raw['occurredAt']}');
    final status = '${raw['status']}';
    if (at == null || (status != 'in_progress' && status != 'done')) return null;
    final destinationId = '${raw['destinationId']}';
    if (destinationId.isEmpty || destinationId == 'null') return null;
    return PendingProgress(
      id: '${raw['id']}',
      destinationId: destinationId,
      destinationIndex: int.tryParse('${raw['destinationIndex']}') ?? 0,
      status: status,
      notes: raw['notes'] == null ? '' : '${raw['notes']}',
      occurredAt: at,
    );
  }
}

int _progressRank(String status) {
  switch (status.trim().toLowerCase()) {
    case 'done':
      return 2;
    case 'in_progress':
      return 1;
    default:
      return 0;
  }
}

/// The waiting updates with [entry] added. Sending the same thing twice (a
/// second tap while still offline) keeps the first time it was done and only
/// refreshes the note, so the server hears one start and one finish per leg.
List<PendingProgress> queueWith(List<PendingProgress> waiting, PendingProgress entry) {
  final out = List<PendingProgress>.from(waiting);
  final at = out.indexWhere((e) => e.destinationId == entry.destinationId && e.status == entry.status);
  if (at >= 0) {
    final first = out[at];
    out[at] = PendingProgress(
      id: first.id,
      destinationId: first.destinationId,
      destinationIndex: entry.destinationIndex,
      status: first.status,
      notes: entry.notes.trim().isNotEmpty ? entry.notes : first.notes,
      occurredAt: first.occurredAt,
    );
    return out;
  }
  out.add(entry);
  return out;
}

/// What the server expects in `occurred_at`: seconds since 1970 (UTC), so the
/// phone's time zone and the server's cannot disagree.
int progressEpoch(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

/// A time for showing on the screen: "2026-09-20 14:05:09", on the phone's clock.
String progressStamp(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}

/// The itinerary as it will be once the waiting updates land, so a guide who
/// marked a leg with no signal sees it marked. An update never lowers a leg: a
/// leg the server already has as done stays done.
List<BookingItineraryItem> withPendingProgress(
    List<BookingItineraryItem> items, List<PendingProgress> waiting) {
  if (waiting.isEmpty) return items;
  return items.map((item) {
    var status = item.progressStatus;
    String? startedAt;
    String? completedAt;
    String? notes;
    for (final e in waiting.where((e) => e.destinationId == item.id)) {
      if (_progressRank(e.status) < _progressRank(status)) continue;
      status = e.status;
      if (e.status == 'in_progress') startedAt = progressStamp(e.occurredAt);
      if (e.status == 'done') completedAt = progressStamp(e.occurredAt);
      if (e.notes.trim().isNotEmpty) notes = e.notes;
    }
    if (status == item.progressStatus && startedAt == null && completedAt == null && notes == null) {
      return item;
    }
    return item.withProgress(status, startedAt: startedAt, completedAt: completedAt, notes: notes);
  }).toList();
}

/// The guide's updates waiting to be sent, kept on the phone per booking so they
/// survive the app being closed.
class GuideProgressQueue {
  static String _key(String bookingId) => 'guide_progress_queue_v1_$bookingId';

  static Future<List<PendingProgress>> load(String bookingId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(bookingId));
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded.map(PendingProgress.fromJson).whereType<PendingProgress>().toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _save(String bookingId, List<PendingProgress> waiting) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (waiting.isEmpty) {
        await prefs.remove(_key(bookingId));
      } else {
        await prefs.setString(_key(bookingId), jsonEncode(waiting.map((e) => e.toJson()).toList()));
      }
    } catch (_) {
      // Nothing more can be done; the update is still shown for this session.
    }
  }

  static Future<List<PendingProgress>> add(String bookingId, PendingProgress entry) async {
    final next = queueWith(await load(bookingId), entry);
    await _save(bookingId, next);
    return next;
  }

  static Future<List<PendingProgress>> remove(String bookingId, String id) async {
    final next = (await load(bookingId)).where((e) => e.id != id).toList();
    await _save(bookingId, next);
    return next;
  }
}
