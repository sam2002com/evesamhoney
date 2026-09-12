import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:LaQuete/itinerary_planner.dart';

/// The app and the server must plan the same trip.
///
/// The rules live in one settings row, but the arithmetic exists twice - in
/// `itinerary_schedule()` for the server and in [ItineraryPlanner] for the live
/// preview. Two implementations of the same contract drift, and the failure is
/// quiet and expensive: the traveller is shown one day and books another.
///
/// `test/fixtures/server_schedule.json` is produced by the real PHP engine
/// (scratchpad/make_fixture.php). This test replays the same trip through the
/// Dart planner and insists the answers match, minute for minute. If either
/// side changes and the other does not, this is what says so.

/// The same five stops the fixture was built from, with the same coordinates
/// and the same driven travel modes.
const _trip = <PlannedInput>[
  PlannedInput(kind: 'site', entityId: '1', name: 'Amboseli', subType: 'Game park',
      day: 1, travelMode: 'Tour vehicle', latlng: '-1.2935302390231982,36.82617187500001'),
  PlannedInput(kind: 'site', entityId: '2', name: 'Karen Museum', subType: 'Museum',
      day: 1, travelMode: 'Tour vehicle', latlng: '-1.3300000,36.7000000'),
  PlannedInput(kind: 'site', entityId: '3', name: 'Diani', subType: 'Beach',
      day: 1, travelMode: 'Tour vehicle', latlng: '-4.3166700,39.5833300'),
  PlannedInput(kind: 'hotel', entityId: '4', name: 'Sarova', subType: '4 Star',
      day: 1, days: 2, travelMode: 'Tour vehicle', latlng: '-1.2833300,36.8166700'),
  PlannedInput(kind: 'site', entityId: '5', name: 'Nairobi Park', subType: 'Game park',
      day: 2, travelMode: 'Tour vehicle', latlng: '-1.3733300,36.8583300'),
];

void main() {
  test('the app plans the trip the server plans', () {
    final file = File('test/fixtures/server_schedule.json');
    expect(file.existsSync(), isTrue,
        reason: 'regenerate with scratchpad/make_fixture.php');

    final server = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final serverStops = (server['stops'] as List).cast<Map<String, dynamic>>();

    // The same trip the fixture was built from.
    ItineraryPlanner.debugSetRules(null);
    final plan = ItineraryPlanner.plan([
      ..._trip,
    ], startDate: DateTime(2026, 10, 1));

    final appStops = <Map<String, dynamic>>[
      for (final day in plan.days)
        for (final row in day.rows)
          {
            'shape': row.shape.name,
            'name': row.name,
            'day': row.day,
            'category': row.category,
            'start': row.startMinutes,
            'end': row.endMinutes,
            'duration': row.durationMinutes,
            'accommodation': row.isAccommodation ? 1 : 0,
            'nights': row.nights,
          },
    ];

    expect(appStops.length, serverStops.length,
        reason: 'the two engines produced a different number of stops');

    for (var i = 0; i < serverStops.length; i++) {
      final want = serverStops[i];
      final got = appStops[i];
      final where = 'stop $i (${want['name']})';
      expect(got['shape'], want['shape'], reason: '$where - shape');
      expect(got['name'], want['name'], reason: where);
      expect(got['day'], want['day'], reason: '$where - day');
      expect(got['category'], want['category'], reason: '$where - category');
      expect(got['duration'], want['duration'], reason: '$where - duration');
      expect(got['accommodation'], want['accommodation'], reason: '$where - accommodation');
      expect(got['start'], want['start'], reason: '$where - start time');
      expect(got['end'], want['end'], reason: '$where - end time');
      expect(got['nights'], want['nights'], reason: '$where - nights');
    }
  });

  test('and warns about the same days', () {
    final file = File('test/fixtures/server_schedule.json');
    final server = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final serverWarnings = (server['warnings'] as List).cast<Map<String, dynamic>>();

    ItineraryPlanner.debugSetRules(null);
    final plan = ItineraryPlanner.plan([
      ..._trip,
    ], startDate: DateTime(2026, 10, 1));

    expect(plan.warnings.length, serverWarnings.length,
        reason: 'one side thinks the day overruns and the other does not');
    for (var i = 0; i < serverWarnings.length; i++) {
      expect(plan.warnings[i].day, serverWarnings[i]['day']);
      expect(plan.warnings[i].endsMinutes, serverWarnings[i]['ends']);
    }
  });
}
