import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'config.dart';

/// What a custom itinerary actually looks like, hour by hour.
///
/// The traveller used to pick destinations and find out what it meant only
/// after submitting, because the schedule was worked out on the server at the
/// moment of booking. Editing a duration has to answer instantly, so the
/// arithmetic runs here - but the numbers it runs on are the operator's, from
/// the same `itinerary_durations` settings row the server reads, so the two
/// cannot disagree about how long a game drive takes.
///
/// Nothing here invents travel time. The server allows a flat two hours
/// between stops, which is a placeholder rather than a measurement, so it is
/// shown as an estimate and labelled as one.

enum StopShape { visit, stay, travel }

@immutable
class DurationRules {
  final int dayStart;
  final int siteDayEnd;
  final int fullDay;
  final int gap;
  final int travel;
  final int transfer;
  final double roadFactor;
  final int roadSpeedKph;
  final int travelMin;
  final int travelRound;
  final int checkIn;
  final int checkOut;
  final Map<String, int> categories;

  /// The shortest visit worth making, and the earliest a day's first drive
  /// leaves. A default-length visit is shortened to fit the site day only when
  /// at least [minVisit] minutes remain; nobody is asked to set off before
  /// [earliestDeparture].
  final int minVisit;
  final int earliestDeparture;

  const DurationRules({
    required this.dayStart,
    required this.siteDayEnd,
    required this.fullDay,
    required this.gap,
    required this.travel,
    this.transfer = 45,
    this.roadFactor = 1.35,
    this.roadSpeedKph = 60,
    this.travelMin = 30,
    this.travelRound = 15,
    required this.checkIn,
    required this.checkOut,
    required this.categories,
    this.minVisit = 90,
    this.earliestDeparture = 5 * 60,
  });

  /// The same seeded numbers migration 024 writes, so an app that has not
  /// reached the server yet still plans a sensible day.
  static const DurationRules fallback = DurationRules(
    dayStart: 8 * 60,
    siteDayEnd: 18 * 60,
    fullDay: 600,
    gap: 30,
    travel: 120,
    checkIn: 14 * 60,
    checkOut: 10 * 60,
    categories: {
      'game park': 300,
      'beach': 240,
      'nature walk': 120,
      'historical site': 120,
      'museum': 120,
      'tourist attraction': 120,
      'restaurant': 90,
      'tour': 180,
      'other': 180,
    },
  );
}

/// One line of the plan as the traveller reads it.
@immutable
class PlannedStop {
  final StopShape shape;
  final String kind; // "site" | "hotel"
  final String entityId;
  final String name;
  final String category;
  final int day;
  final int startMinutes;
  final int endMinutes;
  final int durationMinutes;
  final bool isDefaultDuration;
  final bool isUserModified;

  /// Accommodation only.
  final int nights;
  final DateTime? checkIn;
  final DateTime? checkOut;

  /// True on a travel row: worked out from the distance, not driven.
  final bool isEstimate;

  /// Kilometres, on a travel row that could be measured. -1 otherwise.
  final double distanceKm;

  /// The time the traveller asked for, when it could not be kept because it
  /// would overlap the stop before (or the drive to this one). The stop is
  /// planned at the first feasible minute instead.
  final int? askedMinutes;

  const PlannedStop({
    required this.shape,
    required this.kind,
    required this.entityId,
    required this.name,
    required this.category,
    required this.day,
    required this.startMinutes,
    required this.endMinutes,
    required this.durationMinutes,
    this.isDefaultDuration = true,
    this.isUserModified = false,
    this.nights = 0,
    this.checkIn,
    this.checkOut,
    this.isEstimate = false,
    this.distanceKm = -1,
    this.askedMinutes,
  });

  bool get isAccommodation => shape == StopShape.stay;
}

@immutable
class PlanWarning {
  final int day;
  final int endsMinutes;
  final int recommendedMinutes;
  final String name;

  const PlanWarning({
    required this.day,
    required this.endsMinutes,
    required this.recommendedMinutes,
    required this.name,
  });

  bool get pastMidnight => endsMinutes >= 24 * 60;
}

@immutable
class PlannedDay {
  final int day;
  final DateTime? date;
  final List<PlannedStop> rows;

  const PlannedDay({required this.day, this.date, required this.rows});

  Iterable<PlannedStop> get visits => rows.where((r) => r.shape == StopShape.visit);
  Iterable<PlannedStop> get travel => rows.where((r) => r.shape == StopShape.travel);
  Iterable<PlannedStop> get stays => rows.where((r) => r.shape == StopShape.stay);

  /// When the day's sightseeing finishes, ignoring the overnight stay.
  int get lastVisitEnd =>
      visits.isEmpty ? 0 : visits.map((v) => v.endMinutes).reduce((a, b) => a > b ? a : b);
}

@immutable
class ItineraryPlan {
  final List<PlannedDay> days;
  final List<PlanWarning> warnings;

  const ItineraryPlan({required this.days, required this.warnings});

  bool get isEmpty => days.isEmpty;
}

/// What the planner is given for each destination the traveller picked.
class PlannedInput {
  final String kind;
  final String entityId;
  final String name;
  final String subType;
  final int day;
  final int days;
  final int? startMinutes;
  final int? durationMinutes;
  final bool isUserModified;
  final String travelMode;
  final String latlng;
  final int? scheduledTravelMinutes;
  final int? journeyMinutes;
  final String journeyOrigin;
  final String journeyOriginLatlng;

  const PlannedInput({
    required this.kind,
    required this.entityId,
    required this.name,
    this.subType = '',
    this.day = 1,
    this.days = 1,
    this.startMinutes,
    this.durationMinutes,
    this.isUserModified = false,
    this.travelMode = '',
    this.latlng = '',
    this.scheduledTravelMinutes,
    this.journeyMinutes,
    this.journeyOrigin = '',
    this.journeyOriginLatlng = '',
  });
}

class ItineraryPlanner {
  ItineraryPlanner._();

  static DurationRules _rules = DurationRules.fallback;
  static bool _loaded = false;

  static DurationRules get rules => _rules;
  static bool get isLoaded => _loaded;

  /// Fetch the operator's numbers. A failure leaves whatever was already
  /// loaded: a dropped connection should not quietly reshape somebody's day.
  static Future<void> load() async {
    try {
      final parsed = parseRules(await fetchSettings('itinerary_durations'));
      if (parsed != null) {
        _rules = parsed;
        _loaded = true;
      }
    } catch (_) {
      // Left as it was.
    }
  }

  @visibleForTesting
  static void debugSetRules(DurationRules? rules) {
    _rules = rules ?? DurationRules.fallback;
    _loaded = rules != null;
  }

  static DurationRules? parseRules(String raw) {
    if (raw.trim().isEmpty) return null;
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return null;
    }
    if (decoded is! Map) return null;

    int minutes(Object? value, int fallback) {
      if (value is num) return value.toInt();
      if (value is String) {
        final clock = clockToMinutes(value);
        if (clock >= 0) return clock;
        return int.tryParse(value) ?? fallback;
      }
      return fallback;
    }

    const base = DurationRules.fallback;
    final categories = Map<String, int>.from(base.categories);
    final given = decoded['categories'];
    if (given is Map) {
      given.forEach((key, value) {
        final m = value is num ? value.toInt() : int.tryParse('$value') ?? 0;
        if (m > 0) categories['$key'.trim().toLowerCase()] = m;
      });
    }

    return DurationRules(
      dayStart: minutes(decoded['day_start'], base.dayStart),
      siteDayEnd: minutes(decoded['site_day_end'], base.siteDayEnd),
      fullDay: minutes(decoded['full_day'], base.fullDay),
      gap: minutes(decoded['gap'], base.gap),
      travel: minutes(decoded['travel'], base.travel),
      transfer: minutes(decoded['transfer'], base.transfer),
      roadFactor: decoded['road_factor'] is num
          ? (decoded['road_factor'] as num).toDouble()
          : base.roadFactor,
      roadSpeedKph: minutes(decoded['road_speed_kph'], base.roadSpeedKph),
      travelMin: minutes(decoded['travel_min'], base.travelMin),
      travelRound: minutes(decoded['travel_round'], base.travelRound),
      checkIn: minutes(decoded['check_in'], base.checkIn),
      checkOut: minutes(decoded['check_out'], base.checkOut),
      categories: categories,
    );
  }

  /// "HH:MM" to minutes, or -1 when it is not a time at all.
  static int clockToMinutes(String text) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(text.trim());
    if (match == null) return -1;
    final h = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    if (h < 0 || h > 23 || m < 0 || m > 59) return -1;
    return h * 60 + m;
  }

  /// Minutes to a time a traveller reads, carrying past midnight rather than
  /// wrapping: a day that ends at 25:00 says 1:00 AM, not 1:00 in its morning.
  static String clock(int minutes) {
    final wrapped = minutes % (24 * 60);
    final h = wrapped ~/ 60;
    final m = wrapped % 60;
    final suffix = h < 12 ? 'AM' : 'PM';
    final display = h % 12 == 0 ? 12 : h % 12;
    return '$display:${m.toString().padLeft(2, '0')} $suffix';
  }

  /// "4 hours", "90 minutes", "1 hour 30 minutes" - never "240 min".
  static String spell(int minutes) {
    if (minutes <= 0) return '';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m minutes';
    final hours = h == 1 ? '1 hour' : '$h hours';
    return m == 0 ? hours : '$hours $m minutes';
  }

  /// Kilometres between two "lat,lng" strings, or -1 when either is unusable.
  static double distanceKm(String from, String to) {
    final a = from.trim().split(',');
    final b = to.trim().split(',');
    if (a.length != 2 || b.length != 2) return -1;
    final lat1 = double.tryParse(a[0].trim());
    final lng1 = double.tryParse(a[1].trim());
    final lat2 = double.tryParse(b[0].trim());
    final lng2 = double.tryParse(b[1].trim());
    if (lat1 == null || lng1 == null || lat2 == null || lng2 == null) return -1;

    double rad(double d) => d * math.pi / 180.0;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) *
            math.sin(dLng / 2) * math.sin(dLng / 2);
    return 6371.0 * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  /// How long that drive is likely to take. 0 when it cannot be worked out, so
  /// the caller falls back to the flat allowance rather than guessing.
  ///
  /// Deliberately the same arithmetic as itinerary_travel_minutes() on the
  /// server, driven by the same settings row - a preview that disagreed with
  /// the booking would be worse than no preview.
  static int travelMinutes(String from, String to) {
    final km = distanceKm(from, to);
    if (km < 0) return 0;
    final speed = _rules.roadSpeedKph <= 0 ? 60 : _rules.roadSpeedKph;
    final factor = _rules.roadFactor < 1 ? 1.35 : _rules.roadFactor;
    final round = _rules.travelRound < 1 ? 15 : _rules.travelRound;
    var minutes = (km * factor / speed) * 60;
    var stepped = (minutes / round).ceil() * round;
    if (stepped < _rules.travelMin) stepped = _rules.travelMin;
    if (stepped > 10 * 60) stepped = 10 * 60;
    return stepped;
  }

  /// Whether we are the ones moving the party. Own arrangements are not a
  /// journey to put a vehicle and a charge against.
  static bool needsTravel(String mode) {
    final m = mode.trim().toLowerCase();
    if (m.isEmpty || m == 'none' || m == '--none--') return false;
    return m != 'personal means' && m != 'own arrangement' && m != 'self drive';
  }

  static bool isAccommodation(String kind) {
    final k = kind.trim().toLowerCase();
    return k == 'hotel' || k == 'lodge' || k == 'resort';
  }

  static bool isTransitPoint(String kind) {
    final k = kind.trim().toLowerCase();
    return k == 'airport' || k == 'sgr_station' || k == 'sgr station';
  }

  /// Which rule a destination falls under. The aliases mirror the server's, so
  /// a National Park resolves to the park rule on both sides.
  static String categoryOf(String kind, String subType, [String name = '']) {
    if (isAccommodation(kind)) return 'accommodation';
    var hay = subType.trim().toLowerCase();
    if (hay.isEmpty) hay = name.trim().toLowerCase();

    const aliases = <String, String>{
      'national park': 'game park',
      'game reserve': 'game park',
      'conservancy': 'game park',
      'game park': 'game park',
      'park': 'game park',
      'beach': 'beach',
      'nature walk': 'nature walk',
      'walk': 'nature walk',
      'historical site': 'historical site',
      'history': 'historical site',
      'museum': 'museum',
      'restaurant': 'restaurant',
      'tourist attraction': 'tourist attraction',
      'attraction': 'tourist attraction',
      'tour': 'tour',
      'experience': 'tour',
    };
    for (final entry in aliases.entries) {
      if (hay.contains(entry.key)) return entry.value;
    }
    return 'other';
  }

  static int suggestedDuration(String kind, String subType,
      {String name = '', bool onlySite = false}) {
    if (isAccommodation(kind) || isTransitPoint(kind)) return 0;
    if (onlySite) return _rules.fullDay;
    final category = categoryOf(kind, subType, name);
    return _rules.categories[category] ?? _rules.categories['other'] ?? 180;
  }

  /// Returns human-readable clashes in a computed itinerary. Accommodation is
  /// overnight and therefore deliberately excluded from a day's daytime clock.
  static List<String> scheduleConflicts(ItineraryPlan plan) {
    final conflicts = <String>[];
    for (final day in plan.days) {
      final rows = day.rows.where((row) => !row.isAccommodation).toList()
        ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
      PlannedStop? previous;
      for (final row in rows) {
        if (previous != null && row.startMinutes < previous.endMinutes) {
          conflicts.add('Day ${day.day}: ${row.name} overlaps ${previous.name}');
        }
        if (previous == null || row.endMinutes > previous.endMinutes) {
          previous = row;
        }
      }
    }
    return conflicts;
  }

  /// Lay the whole trip out.
  ///
  /// Visits run in the order they were given, each starting when the one
  /// before it finishes. A stay takes no daytime hours at all - it is checked
  /// into after the day's sightseeing and carries on through the night.
  static ItineraryPlan plan(List<PlannedInput> stops, {
    DateTime? startDate,
    bool pickupRequired = false,
    bool dropoffRequired = false,
    int? totalDays,
    int? submittedSiteCount,
  }) {
    final siteCount = stops.where((s) => !isAccommodation(s.kind) && !isTransitPoint(s.kind)).length;
    final onlySite = (submittedSiteCount ?? siteCount) == 1;

    final byDay = <int, List<PlannedInput>>{};
    for (final stop in stops) {
      byDay.putIfAbsent(stop.day < 1 ? 1 : stop.day, () => []).add(stop);
    }

    final days = <PlannedDay>[];
    final warnings = <PlanWarning>[];
    // Where the party is, carried across days: a day begins where the one
    // before it ended.
    var previousLatLng = '';
    String? pickupTerminal;
    if (pickupRequired) byDay.putIfAbsent(1, () => []);
    final lastDay = totalDays ?? (byDay.isEmpty ? 1 : byDay.keys.reduce((a, b) => a > b ? a : b));
    if (dropoffRequired) byDay.putIfAbsent(lastDay, () => []);

    for (final day in byDay.keys.toList()..sort()) {
      final todays = byDay[day]!;
      final rows = <PlannedStop>[];
      var clock = _rules.dayStart;

      void transfer(String name, int start, int duration, {PlannedInput? stop}) {
        rows.add(PlannedStop(shape: StopShape.travel,
          kind: stop?.kind ?? '', entityId: stop?.entityId ?? '', name: name,
          category: 'travel', day: day, startMinutes: start,
          endMinutes: start + duration, durationMinutes: duration, isEstimate: true));
      }

      // Returns the minute the party arrives, or null when nobody is driven.
      int? travelTo(PlannedInput stop, {int? given, bool opensDay = false}) {
        if (!needsTravel(stop.travelMode)) return null;
        // How far it actually is, when both places have coordinates. The flat
        // allowance is only the fallback - it used to be every leg's answer,
        // which gave the same two hours to a river crossing and a day's drive.
        var leg = stop.scheduledTravelMinutes ?? travelMinutes(previousLatLng, stop.journeyMinutes != null ? stop.journeyOriginLatlng : stop.latlng);
        double km = stop.scheduledTravelMinutes == null ? distanceKm(previousLatLng, stop.journeyMinutes != null ? stop.journeyOriginLatlng : stop.latlng) : -1.0;
        if (leg <= 0) {
          leg = _rules.travel;
          km = -1;
        }
        final target = given ?? stop.startMinutes;
        var start = target == null ? clock : target - leg;
        // The day's first drive leaves at a civilised hour, and the visit
        // then begins when the party arrives.
        if (opensDay && start < _rules.earliestDeparture) start = _rules.earliestDeparture;
        if (start < 0) start = 0;
        rows.add(PlannedStop(
          shape: StopShape.travel,
          kind: stop.kind,
          entityId: stop.entityId,
          name: '${pickupTerminal != null ? 'Pick-up from $pickupTerminal; ' : ''}${stop.journeyMinutes != null ? 'Drop-off at ${stop.journeyOrigin}' : 'Travel to ${stop.name}'}',
          category: 'travel',
          day: day,
          startMinutes: start,
          endMinutes: start + leg,
          durationMinutes: leg,
          isEstimate: stop.scheduledTravelMinutes == null,
          distanceKm: km,
        ));
        clock = start + leg + _rules.gap;
        return start + leg;
      }

      if (day == 1 && pickupRequired) {
        transfer('Pickup', clock, _rules.transfer);
        clock += _rules.transfer + _rules.gap;
      }

      for (final stop in todays.where((s) => !isAccommodation(s.kind))) {
        // The first visit of a day nobody has timed opens the day: sites start
        // at the day's start, and the drive to them is placed before it. Every
        // later visit follows the one before.
        final opensDay = stop.startMinutes == null && rows.isEmpty;
        final given = stop.startMinutes ?? (opensDay ? _rules.dayStart : null);
        final arrives = travelTo(stop, given: given, opensDay: opensDay);
        // A park follows the stop before it, like everything else. Shifting it
        // to a morning or evening drive opened a hole in the afternoon, and the
        // server stopped doing it - a preview that disagrees with the booking
        // is worse than no preview. Its length already reflects that it is a
        // park, and a traveller who wants the evening drive can set the time.
        // A time somebody asked for is honoured where it fits. Where it would
        // overlap the stop before, the stop moves to the first feasible minute
        // - the same rule the server applies - and says what was asked.
        final floor = arrives ?? clock;
        final start = given == null ? clock : (floor > given ? floor : given);
        final asked = (stop.startMinutes != null && start > stop.startMinutes!)
            ? stop.startMinutes
            : null;
        var duration = isTransitPoint(stop.kind) ? (stop.journeyMinutes ?? 0) : (stop.durationMinutes != null && stop.durationMinutes! > 0)
            ? stop.durationMinutes!
            : suggestedDuration(stop.kind, stop.subType,
                name: stop.journeyMinutes != null ? '${stop.kind == 'airport' ? 'Air transport' : 'SGR transport'}: ${stop.journeyOrigin} → ${stop.name}' : stop.name, onlySite: onlySite);
        var end = start + duration;
        // A length nobody chose is kept inside the site day rather than left
        // to run into the night, when enough of the day remains to be worth it.
        if (stop.journeyMinutes == null && !stop.isUserModified && end > _rules.siteDayEnd) {
          final room = _rules.siteDayEnd - start;
          if (room >= _rules.minVisit) {
            duration = room - room % 15;
            end = start + duration;
          }
        }

        rows.add(PlannedStop(
          shape: StopShape.visit,
          kind: stop.kind,
          entityId: stop.entityId,
          name: stop.journeyMinutes != null
              ? '${stop.kind == 'airport' ? 'Air transport' : 'SGR transport'}: ${stop.journeyOrigin} → ${stop.name}'
              : stop.name,
          category: categoryOf(stop.kind, stop.subType, stop.name),
          day: day,
          startMinutes: start,
          endMinutes: end,
          durationMinutes: duration,
          isDefaultDuration: !stop.isUserModified,
          isUserModified: stop.isUserModified,
          askedMinutes: asked,
        ));

        if (end > _rules.siteDayEnd) {
          warnings.add(PlanWarning(
            day: day,
            endsMinutes: end,
            recommendedMinutes: _rules.siteDayEnd,
            name: stop.name,
          ));
        }
        clock = end + _rules.gap;
        if (stop.latlng.trim().isNotEmpty) previousLatLng = stop.latlng;
        pickupTerminal = stop.journeyMinutes != null ? stop.name : null;
      }

      for (final stop in todays.where((s) => isAccommodation(s.kind))) {
        travelTo(stop);
        final nights = stop.days < 1 ? 1 : stop.days;
        final checkIn = stop.startMinutes ??
            (clock > _rules.checkIn ? clock : _rules.checkIn);
        rows.add(PlannedStop(
          shape: StopShape.stay,
          kind: stop.kind,
          entityId: stop.entityId,
          name: stop.name,
          category: 'accommodation',
          day: day,
          startMinutes: checkIn,
          endMinutes: _rules.checkOut,
          durationMinutes: 0,
          isDefaultDuration: stop.startMinutes == null,
          isUserModified: stop.startMinutes != null,
          nights: nights,
          checkIn: startDate?.add(Duration(days: day - 1)),
          checkOut: startDate?.add(Duration(days: day - 1 + nights)),
        ));
        if (stop.latlng.trim().isNotEmpty) previousLatLng = stop.latlng;
        pickupTerminal = stop.journeyMinutes != null ? stop.name : null;
      }

      if (day == lastDay && dropoffRequired) {
        transfer('Drop-off', clock, _rules.transfer);
      }

      days.add(PlannedDay(
        day: day,
        date: startDate?.add(Duration(days: day - 1)),
        rows: rows,
      ));
    }

    return ItineraryPlan(days: days, warnings: warnings);
  }
}
